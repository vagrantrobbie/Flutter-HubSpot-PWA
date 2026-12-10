const crypto = require("crypto");

const JWT_ISSUER = "hubspot.vagrant.nz";
const JWT_AUDIENCE = "flutterpwa";
const SAML_VERIFY_URL = "https://hubspot.vagrant.nz/mobile-auth";
const JWT_COOKIE_NAME = "flutterpwa_jwt";
const HSMEM_COOKIE_NAME = "__hsmem";
const ALLOWED_PRODUCT_PROPERTIES = ["name", "description", "price", "quantity"];

exports.main = async (context) => {
  const privateAppToken = process.env.PRIVATE_APP_ACCESS_TOKEN;
  const jwtSecret = process.env.MOBILE_APP_JWT_SECRET;

  if (!privateAppToken || !jwtSecret) {
    console.error("Missing required secrets for ProductFunction.");
    return {
      statusCode: 500,
      body: { error: "Server configuration is incomplete." },
    };
  }

  const method = String(context.method || "GET").toUpperCase();
  const auth = await authenticateRequest(context, { jwtSecret });

  if (!auth.ok) {
    return {
      statusCode: auth.statusCode,
      body: { error: auth.error },
    };
  }

  if (method === "GET") {
    return getProduct(context, { privateAppToken });
  }

  if (method === "PATCH" || method === "POST") {
    return updateProduct(context, { privateAppToken, auth });
  }

  return {
    statusCode: 405,
    body: { error: `Method '${method}' is not supported.` },
  };
};

async function getProduct(context, { privateAppToken }) {
  const productId = getQueryParam(context.params, "id");
  if (!productId) {
    return {
      statusCode: 400,
      body: { error: "Missing required 'id' query parameter" },
    };
  }

  try {
    const response = await fetch("https://api.hubapi.com/collector/v3/graphql", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${privateAppToken}`,
      },
      body: JSON.stringify({
        query: GET_PRODUCT_GRAPHQL_QUERY,
        variables: { id: String(productId) },
      }),
    });

    const payload = await response.json();

    if (!response.ok || payload.errors) {
      console.error("GraphQL request failed:", JSON.stringify(payload));
      return {
        statusCode: response.ok ? 400 : response.status,
        body: {
          error: "GraphQL query failed",
          details: payload.errors || payload,
        },
      };
    }

    if (!payload?.data?.CRM?.product) {
      return {
        statusCode: 404,
        body: { error: `Product '${productId}' not found` },
      };
    }

    return {
      statusCode: 200,
      headers: {
        "Cache-Control": "no-store",
      },
      body: {
        data: payload.data,
      },
    };
  } catch (err) {
    console.error("Serverless GraphQL lookup error:", err);
    return {
      statusCode: 500,
      body: { error: "Internal server error" },
    };
  }
}

async function updateProduct(context, { privateAppToken, auth }) {
  try {
    if (auth.authMode === "crm_contact" && /^\d+$/.test(auth.subjectId)) {
      const liveContact = await fetchContactProfile({
        privateAppToken,
        contactId: auth.subjectId,
      });

      if (!liveContact) {
        return {
          statusCode: 401,
          body: { error: "Unauthorised: contact record is no longer active." },
        };
      }
    } else {
      // If __hsmem accompanies an Okta SAML JWT write, verify the SAML session is still active
      const hsmemCookie = getCookieValue(context?.headers, HSMEM_COOKIE_NAME);
      if (hsmemCookie) {
        const isSamlValid = await verifySamlSessionCookie(hsmemCookie);
        if (!isSamlValid) {
          return {
            statusCode: 401,
            body: { error: "Unauthorised: HubSpot SAML SSO session has expired." },
          };
        }
      }
    }
  } catch (err) {
    console.error("Session verification error:", err);
    return {
      statusCode: 500,
      body: { error: "Unable to verify session status." },
    };
  }

  const body = context.body || {};
  const productId = String(
    body.productId || getQueryParam(context.params, "id") || ""
  ).trim();
  const idempotencyKey =
    getHeader(context.headers, "x-idempotency-key") ||
    String(body.submissionId || "").trim();

  if (!productId || !/^\d+$/.test(productId)) {
    return {
      statusCode: 400,
      body: { error: "A valid numeric productId is required." },
    };
  }

  const incomingProps =
    body.properties && typeof body.properties === "object"
      ? body.properties
      : {};
  const sanitizedProperties = {};

  for (const field of ALLOWED_PRODUCT_PROPERTIES) {
    if (Object.prototype.hasOwnProperty.call(incomingProps, field)) {
      const rawVal = incomingProps[field];
      if (rawVal === null || rawVal === undefined) {
        continue;
      }
      const trimmed = String(rawVal).trim();

      if (field === "name" && trimmed.length === 0) {
        return {
          statusCode: 400,
          body: { error: "Product name cannot be empty." },
        };
      }
      if (
        field === "price" &&
        trimmed.length > 0 &&
        Number.isNaN(Number(trimmed))
      ) {
        return {
          statusCode: 400,
          body: { error: "Price must be a valid number." },
        };
      }
      if (
        field === "quantity" &&
        trimmed.length > 0 &&
        !/^-?\d+$/.test(trimmed)
      ) {
        return {
          statusCode: 400,
          body: { error: "Quantity must be a whole integer." },
        };
      }

      sanitizedProperties[field] = trimmed;
    }
  }

  if (Object.keys(sanitizedProperties).length === 0) {
    return {
      statusCode: 400,
      body: { error: "No valid product properties supplied to update." },
    };
  }

  try {
    const updateUrl = `https://api.hubapi.com/crm/v3/objects/products/${encodeURIComponent(
      productId
    )}?properties=name,description,price,quantity,hs_sku,hs_images,createdate`;

    const response = await fetch(updateUrl, {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${privateAppToken}`,
      },
      body: JSON.stringify({ properties: sanitizedProperties }),
    });

    const payload = await response.json();

    if (!response.ok) {
      console.error("HubSpot product PATCH failed:", JSON.stringify(payload));
      return {
        statusCode: response.status,
        body: {
          error: payload?.message || "Failed to update HubSpot product.",
        },
      };
    }

    const props = payload.properties || {};
    const createdEpoch = props.createdate ? Date.parse(props.createdate) : null;

    return {
      statusCode: 200,
      headers: {
        "Cache-Control": "no-store",
      },
      body: {
        data: {
          submissionId: idempotencyKey || null,
          updatedBy: auth.subjectId,
          product: {
            hs_object_id: Number(payload.id),
            name: props.name ?? null,
            description: props.description ?? null,
            price: props.price ?? null,
            quantity: props.quantity ?? null,
            hs_sku: props.hs_sku ?? null,
            hs_images: props.hs_images ?? null,
            createdate: Number.isNaN(createdEpoch) ? null : createdEpoch,
          },
        },
      },
    };
  } catch (err) {
    console.error("ProductFunction update error:", err);
    return {
      statusCode: 500,
      body: { error: "Internal server error while updating product." },
    };
  }
}

async function authenticateRequest(context, { jwtSecret }) {
  const rawToken = extractJwtToken(context);
  if (rawToken) {
    const verification = verifyAppJwt(rawToken, jwtSecret);
    if (!verification.valid) {
      return {
        ok: false,
        statusCode: 401,
        error: verification.error,
      };
    }

    const payload = verification.payload;
    if (payload.canWrite === false && String(context.method || "GET").toUpperCase() !== "GET") {
      return {
        ok: false,
        statusCode: 403,
        error: "Forbidden: your account does not have write access.",
      };
    }

    return {
      ok: true,
      authMode: payload.authMode || (/^\d+$/.test(String(payload.sub)) ? "crm_contact" : "saml_sso"),
      subjectId: String(payload.sub),
      email: payload.email || "Okta SSO",
      firstName: payload.firstName || "",
      lastName: payload.lastName || "",
    };
  }

  // Fallback if __hsmem cookie is sent directly before JWT is cached
  const hsmemCookie = getCookieValue(context?.headers, HSMEM_COOKIE_NAME);
  if (hsmemCookie) {
    const isSamlValid = await verifySamlSessionCookie(hsmemCookie);
    if (isSamlValid) {
      const ssoHash = crypto
        .createHash("sha256")
        .update(hsmemCookie)
        .digest("hex")
        .slice(0, 16);
      return {
        ok: true,
        authMode: "saml_sso",
        subjectId: `sso:${ssoHash}`,
        email: "Okta SSO",
        firstName: "",
        lastName: "",
      };
    }
  }

  return {
    ok: false,
    statusCode: 401,
    error: "Unauthorised: valid Bearer token or active HubSpot SSO session required.",
  };
}

async function verifySamlSessionCookie(hsmemCookie) {
  if (!hsmemCookie || typeof hsmemCookie !== "string") {
    return false;
  }

  const response = await fetch(SAML_VERIFY_URL, {
    method: "GET",
    headers: {
      Cookie: `${HSMEM_COOKIE_NAME}=${hsmemCookie}`,
      Accept: "text/html",
    },
    redirect: "manual",
  });

  if (response.status !== 200) {
    return false;
  }

  const locationHeader = response.headers.get("location") || "";
  if (locationHeader.includes("/_hcms/mem/")) {
    return false;
  }

  const setCookieHeader = response.headers.get("set-cookie") || "";
  if (setCookieHeader.includes(`${HSMEM_COOKIE_NAME}=;`)) {
    return false;
  }

  return true;
}

function getHeader(headers, targetName) {
  if (!headers || typeof headers !== "object") {
    return undefined;
  }
  const lowerTarget = targetName.toLowerCase();
  for (const [key, value] of Object.entries(headers)) {
    if (key.toLowerCase() === lowerTarget) {
      return Array.isArray(value) ? value[0] : value;
    }
  }
  return undefined;
}

function getCookieValue(headers, cookieName) {
  const cookieHeader = getHeader(headers, "cookie");
  if (!cookieHeader || typeof cookieHeader !== "string") {
    return undefined;
  }
  const prefix = `${cookieName}=`;
  for (const rawPart of cookieHeader.split(";")) {
    const trimmed = rawPart.trim();
    if (trimmed.startsWith(prefix)) {
      return trimmed.slice(prefix.length).trim().replace(/^"|"$/g, "");
    }
  }
  return undefined;
}

function getQueryParam(params, key) {
  const raw = params?.[key];
  if (Array.isArray(raw)) {
    return raw[0];
  }
  return raw;
}

function extractJwtToken(context) {
  const authHeader = getHeader(context?.headers, "authorization");
  if (authHeader && authHeader.toLowerCase().startsWith("bearer ")) {
    const bearer = authHeader.slice(7).trim();
    if (bearer) {
      return bearer;
    }
  }
  const cookieToken = getCookieValue(context?.headers, JWT_COOKIE_NAME);
  if (cookieToken) {
    return cookieToken;
  }
  if (typeof context?.body?.token === "string" && context.body.token.trim()) {
    return context.body.token.trim();
  }
  return undefined;
}

function base64UrlEncode(input) {
  const buffer = Buffer.isBuffer(input)
    ? input
    : Buffer.from(String(input), "utf8");
  return buffer
    .toString("base64")
    .replace(/=/g, "")
    .replace(/\+/g, "-")
    .replace(/\//g, "_");
}

function base64UrlDecodeToString(input) {
  const normalized = String(input).replace(/-/g, "+").replace(/_/g, "/");
  const paddingLength = (4 - (normalized.length % 4)) % 4;
  const padded = normalized + "=".repeat(paddingLength);
  return Buffer.from(padded, "base64").toString("utf8");
}

function verifyAppJwt(token, secret) {
  if (!token || typeof token !== "string" || !secret) {
    return { valid: false, error: "Missing bearer token." };
  }

  const parts = token.split(".");
  if (parts.length !== 3) {
    return { valid: false, error: "Malformed JWT." };
  }

  const [encodedHeader, encodedPayload, encodedSignature] = parts;

  let header;
  let payload;
  try {
    header = JSON.parse(base64UrlDecodeToString(encodedHeader));
    payload = JSON.parse(base64UrlDecodeToString(encodedPayload));
  } catch (_) {
    return { valid: false, error: "Invalid JWT encoding." };
  }

  if (header?.alg !== "HS256" || header?.typ !== "JWT") {
    return { valid: false, error: "Unsupported JWT algorithm." };
  }

  const signingInput = `${encodedHeader}.${encodedPayload}`;
  const expectedSigBuffer = Buffer.from(
    base64UrlEncode(
      crypto.createHmac("sha256", secret).update(signingInput).digest()
    ),
    "utf8"
  );
  const actualSigBuffer = Buffer.from(encodedSignature, "utf8");

  if (
    expectedSigBuffer.length !== actualSigBuffer.length ||
    !crypto.timingSafeEqual(expectedSigBuffer, actualSigBuffer)
  ) {
    return { valid: false, error: "Invalid JWT signature." };
  }

  const nowSeconds = Math.floor(Date.now() / 1000);
  if (typeof payload?.exp !== "number" || nowSeconds >= payload.exp) {
    return { valid: false, error: "Session token has expired." };
  }

  if (payload?.iss !== JWT_ISSUER || payload?.aud !== JWT_AUDIENCE) {
    return { valid: false, error: "Invalid JWT issuer or audience." };
  }

  if (!payload?.sub) {
    return { valid: false, error: "Missing subject claim." };
  }

  return { valid: true, payload };
}

async function fetchContactProfile({ privateAppToken, contactId }) {
  const url = `https://api.hubapi.com/crm/v3/objects/contacts/${encodeURIComponent(
    String(contactId)
  )}?properties=email,firstname,lastname`;

  const response = await fetch(url, {
    method: "GET",
    headers: {
      Authorization: `Bearer ${privateAppToken}`,
      Accept: "application/json",
    },
  });

  if (!response.ok) {
    return null;
  }

  const contact = await response.json();
  if (contact?.archived) {
    return null;
  }

  return {
    contactId: String(contact.id),
    email: contact.properties?.email || "",
    firstName: contact.properties?.firstname || "",
    lastName: contact.properties?.lastname || "",
  };
}

const GET_PRODUCT_GRAPHQL_QUERY = `
  query GetProduct($id: String!) {
    CRM {
      product(uniqueIdentifier: "hs_object_id", uniqueIdentifierValue: $id) {
        hs_object_id
        description
        createdate
        hs_sku
        name
        price
        quantity
        hs_images
      }
    }
  }
`;

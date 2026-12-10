const crypto = require("crypto");

const JWT_ISSUER = "hubspot.vagrant.nz";
const JWT_AUDIENCE = "flutterpwa";
const SAML_VERIFY_URL = "https://hubspot.vagrant.nz/mobile-auth";
const JWT_TTL_SECONDS = 7 * 24 * 60 * 60; // 7 days
const EXPECTED_CLIENT = "FlutterPWA";
const JWT_COOKIE_NAME = "flutterpwa_jwt";
const HSMEM_COOKIE_NAME = "__hsmem";

exports.main = async (context) => {
  const privateAppToken = process.env.PRIVATE_APP_ACCESS_TOKEN;
  const jwtSecret = process.env.MOBILE_APP_JWT_SECRET;

  if (!privateAppToken || !jwtSecret) {
    console.error("Missing required secrets for AuthSessionFunction.");
    return {
      statusCode: 500,
      body: { error: "Server authentication configuration is incomplete." },
    };
  }

  if (!hasValidClientMarker(context)) {
    return {
      statusCode: 403,
      body: { error: "Forbidden: missing client verification marker." },
    };
  }

  try {
    const auth = await authenticateSessionExchange(context, {
      jwtSecret,
      privateAppToken,
    });

    if (!auth.ok) {
      return {
        statusCode: auth.statusCode,
        body: { error: auth.error },
      };
    }

    const canWrite = true;

    const signed = signAppJwt(
      {
        subjectId: auth.subjectId,
        authMode: auth.authMode,
        email: auth.email || "Okta SSO",
        firstName: auth.firstName || "",
        lastName: auth.lastName || "",
        canWrite,
      },
      jwtSecret
    );

    return {
      statusCode: 200,
      headers: {
        "Cache-Control": "no-store",
      },
      body: {
        token: signed.token,
        expiresAt: signed.expiresAt,
        contact: {
          id: auth.subjectId,
          authMode: auth.authMode,
          email: signed.payload.email,
          firstName: signed.payload.firstName,
          lastName: signed.payload.lastName,
          canWrite,
        },
      },
    };
  } catch (err) {
    console.error("AuthSessionFunction error:", err);
    return {
      statusCode: 500,
      body: { error: "Unable to establish authenticated session." },
    };
  }
};

async function authenticateSessionExchange(context, { jwtSecret, privateAppToken }) {
  // 1. Refreshing an existing signed JWT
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
    if (payload.authMode === "crm_contact" && /^\d+$/.test(String(payload.sub))) {
      const liveContact = await fetchContactProfile({
        privateAppToken,
        contactId: String(payload.sub),
      });
      if (!liveContact) {
        return {
          ok: false,
          statusCode: 401,
          error: "Contact record is no longer active.",
        };
      }
      return {
        ok: true,
        authMode: "crm_contact",
        subjectId: liveContact.contactId,
        email: liveContact.email || payload.email,
        firstName: liveContact.firstName || payload.firstName,
        lastName: liveContact.lastName || payload.lastName,
      };
    }

    // For SAML SSO sessions, re-verify __hsmem if included in the request
    const hsmemCookie = extractHsmemCookie(context);
    if (hsmemCookie) {
      const isSamlValid = await verifySamlSessionCookie(hsmemCookie);
      if (!isSamlValid) {
        return {
          ok: false,
          statusCode: 401,
          error: "HubSpot SAML SSO session has expired. Please sign in again.",
        };
      }
    }

    return {
      ok: true,
      authMode: payload.authMode || "saml_sso",
      subjectId: String(payload.sub),
      email: payload.email || "Okta SSO",
      firstName: payload.firstName || "",
      lastName: payload.lastName || "",
    };
  }

  // 2. HubSpot Contact List Membership session (when context.contact.vid is populated)
  if (
    context.contact &&
    context.contact.isLoggedIn === true &&
    context.contact.vid
  ) {
    const liveContact = await fetchContactProfile({
      privateAppToken,
      contactId: String(context.contact.vid),
    });
    if (!liveContact) {
      return {
        ok: false,
        statusCode: 401,
        error: "Contact record is no longer active.",
      };
    }

    return {
      ok: true,
      authMode: "crm_contact",
      subjectId: liveContact.contactId,
      email: liveContact.email || context.contact.email || "",
      firstName: liveContact.firstName || context.contact.firstname || "",
      lastName: liveContact.lastName || context.contact.lastname || "",
    };
  }

  // 3. Unfiltered Okta SAML 2.0 SSO session (__hsmem verified against HubSpot's SAML gate)
  const hsmemCookie = extractHsmemCookie(context);
  if (hsmemCookie) {
    const isSamlValid = await verifySamlSessionCookie(hsmemCookie);
    if (!isSamlValid) {
      return {
        ok: false,
        statusCode: 401,
        error: "Unauthorised: HubSpot SAML SSO cookie is invalid or expired.",
      };
    }

    // Optional enrichment if visitor also carries a known CRM contact vid
    if (context.contact && context.contact.vid) {
      const liveContact = await fetchContactProfile({
        privateAppToken,
        contactId: String(context.contact.vid),
      });
      if (liveContact) {
        return {
          ok: true,
          authMode: "crm_contact",
          subjectId: liveContact.contactId,
          email: liveContact.email,
          firstName: liveContact.firstName,
          lastName: liveContact.lastName,
        };
      }
    }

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

function extractHsmemCookie(context) {
  const fromCookie = getCookieValue(context?.headers, HSMEM_COOKIE_NAME);
  if (fromCookie) {
    return fromCookie;
  }
  if (typeof context?.body?.hsmem === "string" && context.body.hsmem.trim()) {
    return context.body.hsmem.trim().replace(/^"|"$/g, "");
  }
  return undefined;
}

function hasValidClientMarker(context) {
  if (context?.body && context.body.client === EXPECTED_CLIENT) {
    return true;
  }
  return getHeader(context?.headers, "x-requested-with") === EXPECTED_CLIENT;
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

function signAppJwt(
  { subjectId, authMode, email, firstName, lastName, canWrite },
  secret
) {
  const nowSeconds = Math.floor(Date.now() / 1000);
  const expSeconds = nowSeconds + JWT_TTL_SECONDS;

  const header = { alg: "HS256", typ: "JWT" };
  const payload = {
    iss: JWT_ISSUER,
    aud: JWT_AUDIENCE,
    sub: String(subjectId),
    authMode: authMode || "saml_sso",
    email: email || "Okta SSO",
    firstName: firstName || "",
    lastName: lastName || "",
    canWrite: Boolean(canWrite),
    iat: nowSeconds,
    exp: expSeconds,
    jti: crypto.randomUUID(),
  };

  const encodedHeader = base64UrlEncode(JSON.stringify(header));
  const encodedPayload = base64UrlEncode(JSON.stringify(payload));
  const signingInput = `${encodedHeader}.${encodedPayload}`;

  const signature = crypto
    .createHmac("sha256", secret)
    .update(signingInput)
    .digest();
  const encodedSignature = base64UrlEncode(signature);

  return {
    token: `${signingInput}.${encodedSignature}`,
    expiresAt: new Date(expSeconds * 1000).toISOString(),
    payload,
  };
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

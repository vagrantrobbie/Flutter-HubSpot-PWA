exports.main = async (context, sendResponse) => {
    const token = process.env.PRIVATE_APP_ACCESS_TOKEN;

    if (!token) {
        return {
            statusCode: 500,
            body: { error: "Missing PRIVATE_APP_ACCESS_TOKEN" },
        };
    }

    const productId = context.params?.id;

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
                Authorization: `Bearer ${token}`,
            },
            body: JSON.stringify({
                query: graphqlQuery,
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
            body: {
                data: payload?.data
            },
        };
    } catch (err) {
        console.error("Serverless GraphQL lookup error:", err);
        return {
            statusCode: 500,
            body: { error: "Internal server error" },
        };
    }
};

const graphqlQuery = `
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
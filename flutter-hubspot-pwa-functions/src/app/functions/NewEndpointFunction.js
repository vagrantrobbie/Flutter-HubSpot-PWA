exports.main = async (context, sendResponse) => {
  const token = process.env.PRIVATE_APP_ACCESS_TOKEN;

  if (!token) {
    return {
      statusCode: 500,
      body: { error: "Missing PRIVATE_APP_ACCESS_TOKEN" },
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
    query MyQuery {
      CRM {
        product_collection {
          items {
            description
            createdate
            hs_sku
            name
            price
            quantity
          }
        }
      }
    }
  `;
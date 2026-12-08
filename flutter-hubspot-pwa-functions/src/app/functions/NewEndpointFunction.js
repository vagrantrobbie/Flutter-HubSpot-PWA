exports.main = async (context, sendResponse) => {
  sendResponse({
    statusCode: 200,
    headers: {
      "Content-Type": "application/json",
    },
    body: {
      ok: true,
      query: context.query || {},
    },
  });
};

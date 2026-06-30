const { buildGreeting } = require("lab-utils");

exports.handler = async (event) => {
  const name = event?.name ?? "mundo";

  return {
    statusCode: 200,
    body: JSON.stringify({
      message: buildGreeting(name),
      event
    })
  };
};
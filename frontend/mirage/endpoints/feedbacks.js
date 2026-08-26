export default function feedbackRoutes(server) {

	server.post("/feedback", (schema, request) => {
    const requestBody = JSON.parse(request.requestBody);
    if(requestBody.feedback_msg?.trim()?.length > 0) {
		  return new Response(204, {}, {});
    }
    else {
      throw new Error('Throwing error');
    }
	});
}

export default function userFeedback(server) {

  server.get('/api/_/feedback',(schema, request) => {
    return [
      {
        'context_id': +request.queryParams.context_id,
        'parent_context_id': +request.queryParams.parent_context_id,
        'sentiment': request.queryParams.sentiment || 'positive'
      }
    ];
  }
	);

  server.post('/api/_/feedback', (schema, request) => {
    const payload = JSON.parse(request.requestBody);
    return payload;
  });

}

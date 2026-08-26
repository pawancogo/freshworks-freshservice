import cannedResponseFolders from 'freshservice/mirage/fixtures/canned-response-folders';
import cannedResponsesForFolder from 'freshservice/mirage/fixtures/canned-responses-for-folder';
import cannedResponsesWithDetails from 'freshservice/mirage/fixtures/canned-responses-with-details';

export default function cannedResponseRoutes(server) {
	server.get('/api/_/canned_response_folders', () => ({ canned_response_folders: cannedResponseFolders }));

	server.get('/api/_/canned_response_folders/:id', (schema, request) => ({
			canned_response_folder: cannedResponseFolders.filter((item) => item.id === +request.params.id)
	}));

	server.get('/api/_/canned_response_folders/:id/canned_responses', (schema, request) => {
		if(!request.params.id)
			return cannedResponsesForFolder;
		return {
			canned_responses: cannedResponsesForFolder.canned_responses.filter((item) => item.folder_id === +request.params.id),
			meta: cannedResponsesForFolder.meta
		}
	});

	server.get('/api/_/canned_responses/:id', (schema, request) => ({ canned_response: cannedResponsesWithDetails.find(item => item.id === +request.params.id) }));

	server.get('/api/_/canned_responses', (schema, request) => {
		if(!request.queryParams.recent_ids)
			return { canned_responses: cannedResponsesWithDetails };
		return {
			canned_responses: cannedResponsesWithDetails.filter(({ id }) => {
					return request.queryParams.recent_ids.split(",").includes(String(id));
			})
		}
	});

	server.get('/api/_/canned_responses/search', (schema, request) => {
		if(!request.queryParams.search_string)
			return cannedResponsesForFolder;
		return {
			...cannedResponsesForFolder,
			canned_responses: cannedResponsesForFolder.canned_responses.filter((elem) => elem.title.toLowerCase().includes(request.queryParams.search_string.toLowerCase()))
		}
	});

	server.get('/api/_/canned_response_folders/autocomplete', (schema, request) => ({
		canned_response_folders: cannedResponseFolders.filter((elem) => elem.name.toLowerCase().includes(request.queryParams.q.toLowerCase()))
	}));
}

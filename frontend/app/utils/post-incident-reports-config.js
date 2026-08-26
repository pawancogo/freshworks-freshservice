/**
 * Fetches or updates the PIR configuration from the API based on the method.
 * @param {string} workspaceId - The workspace ID to include as a query parameter.
 * @param {Object} [data] - The data to send for PUT requests.
 * @param {string} [method='GET'] - The HTTP method ('GET' or 'PUT').
 * @returns {Promise<Object>} The PIR configuration data.
 */
export async function pirConfigRequest(
	fetchService,
	workspaceId,
	method = 'GET',
	data = null
) {
	const options = {
		method,
	};

	if (method === 'PUT' && data) {
		options.body = data;
	}

	const response = await fetchService.request(
		`post-incident-reports/config?workspace_id=${workspaceId}`,
		options
	);

	if (!response) {
		throw new Error(`HTTP error! Status: ${response.status}`);
	}

	return response;
}

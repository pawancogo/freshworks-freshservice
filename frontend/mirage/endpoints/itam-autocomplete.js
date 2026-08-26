// Helper function for ITAM autocomplete endpoints
const createItamAutocompleteHandler = (entityType, entityName) => {
	return (schema, request) => {
		const advanced = request.queryParams.advanced;
		const ids = advanced?.match(/id in \(([^)]+)\)/);
		
		if (ids) {
			const idArray = ids[1].split(',').map(id => parseInt(id.trim()));
			return {
				results: idArray.map(id => ({ 
					id, 
					text: `${entityName} ${id}`, 
					url: `/${entityType}/${id}` 
				}))
			};
		}
		return { results: [] };
	};
};

export default function itamAutocompleteRoutes(server) {
	// ITAM autocomplete endpoints for advanced filters
	server.get('/api/_/itam/device/autocomplete', createItamAutocompleteHandler('device', 'Device'));
	server.get('/api/_/itam/businessservicetype/autocomplete', createItamAutocompleteHandler('businessservicetype', 'Business Service Type'));
}


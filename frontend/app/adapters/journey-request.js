import JourneyBaseAdapter from './journey-base';

export default class JourneyRequestAdapter extends JourneyBaseAdapter {

	pathForType = () => {
		return "requests";
	}

	query(store, type, query) {
		if (query.query_hash || query.advanced_query_hash) {
			// Use POST for query_hash
			const url = this.getApiUrl(query); // Always includes ?page & per_page
			Object.keys(query).forEach(key => key !== 'query_hash' && key !== 'advanced_query_hash' && delete query[key]);

			const data = {};
			if (query.query_hash) { 
				data.query_hash = JSON.parse(query.query_hash);
			}
			if (query.advanced_query_hash) {
				data.advanced_query_hash = JSON.parse(query.advanced_query_hash);
			}
			return this.ajax(url, 'POST', { data });    

		} else {
			// Standard GET
			return super.query(store, type, query);
		}
	}

	getApiUrl(query) {
		const baseUrl = `journeys/requests/list`;

		const params = new URLSearchParams();
		const queryParams = ['page', 'per_page', 'order_by', 'order_type'];
		queryParams.forEach(param => {
			if (query[param]) {
				params.append(param, query[param]);
			}
		});

		return `${this.host}/${baseUrl}?${params.toString()}`;
	}

	urlForUpdateRecord(id, modelName, snapshot) {
    return this.buildUrl(snapshot.attr('displayId'));
	}

	buildUrl(displayId) {
		return `${this.host}/journeys/requests/${displayId}`;
	}
}

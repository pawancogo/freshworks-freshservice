import SERVICE_ASSOCIATED_CHANGES from 'freshservice/mirage/fixtures/associated-changes';

const PER_PAGE = 30;

const getPaginatedDataFromArray = (data, pageSize, page = 1) => {
	let start = pageSize * (page -1);
	let end = pageSize * page;
	let total_pages = Math.ceil(data.length / pageSize);
	return {
		data: data.slice(start, end),
		has_next: end < data.length,
		total: data.length,
		total_pages,
		page,
		offset: ++page
	}
};

const getPaginatedData = (data, pageSize = PER_PAGE, page = 1) => {
	const count = data.length;
	const startIndex = (+page - 1) * pageSize;
	const rem = count - (+page * pageSize);

return {
		data: data.slice(startIndex, startIndex + pageSize),
		meta: {
			current: page,
			next: rem > 0 ? page + 1 : null,
			prev: page - 1 > 0 ? page - 1 : 0,
			last: Math.ceil(count / pageSize),
			total_count: count,
		}
	};
}

function getPCRPaginateFilterIndex(schema, request, entityName) {
	let params = request.requestBody ? JSON.parse(request.requestBody) : request.queryParams;
	if ('only' in params){
		return {
			count: schema.db[entityName].length
		}
	}

	if(params.data_hash.includes('service_id')) {
		const dataHash = JSON.parse(params.data_hash);
		const serviceCondition = dataHash.find((condition) => condition.condition === 'service_id');

		let paginatedResult = { data: [], total: 0 };
		let headers = {};
		if (entityName === 'changes') {
			const filtered = schema.changes.all().filter((change) => change.assoc_assets.some((item) => serviceCondition.value.includes(`${item}`)));
			const results = this.serialize(filtered);
			const associatedItems = results[entityName].map((change) => ({ ...change, workspace: { id: change.workspace_id } }));
			paginatedResult = getPaginatedDataFromArray(associatedItems, PER_PAGE, params.page);
			headers = SERVICE_ASSOCIATED_CHANGES[0];
		} else if (entityName === 'tickets') {
			const filtered = schema.tickets.all().filter((ticket) => serviceCondition.value.includes(`${ ticket.assoc_asset_id}`));
			const results = this.serialize(filtered);
			const associatedItems = results[entityName];
			paginatedResult = getPaginatedDataFromArray(associatedItems, +params.per_page, +params.page);
		}
		return {
			...headers,
			data: paginatedResult.data,
			total_records: paginatedResult.total
		}
	} else {
		let { per_page, page } = params;
		let { data, has_next } = getPaginatedDataFromArray(schema.db[entityName], per_page, page);
		return {
			data,
			has_next
		}
	}
}

export {
	getPCRPaginateFilterIndex,
	getPaginatedDataFromArray,
	getPaginatedData
}

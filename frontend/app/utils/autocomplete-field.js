import {
	DEVICE42_AUTOCOMPLETE_FIELDS,
	MODIFIED_SEARCH_QUERY_FIELDS,
	ADVANCED_ITAM_FILTER_FIELD_TO_ROUTE_MAP
} from 'freshservice/constants/advanced-view-query-form';

const modifiedSearchQuery = (model, url, term, fieldName) => {
	if (MODIFIED_SEARCH_QUERY_FIELDS.includes(fieldName)){
		if(DEVICE42_AUTOCOMPLETE_FIELDS.includes(fieldName)){
			return itamSearchQuery(url, term, fieldName);
		}
	}
	return {
		url: url,
		term: term
	};
}

const itamSearchQuery = (url, term, fieldName) => {
	const searchField = (() => {
		switch (fieldName) {
			case 'associated_itam_device_physicalsubtypes':
				return 'physicalsubtype';
			case 'associated_itam_resources':
				return 'resource_name';
			default:
				return 'name';
		}
	})();
  const searchCondition = `${searchField} contains ("${term}")`;  

  return {
		url: url,
		term: searchCondition
	};
}

const searchQueryPath = (fieldName) => { // default is 'q'
	if(DEVICE42_AUTOCOMPLETE_FIELDS.includes(fieldName)){
		return 'advanced';
	}
	return false;
}

const fetchFieldValueFromAPI = (fieldName, fieldValue) => {
  const url = buildAutocompleteFieldUrl(fieldName, fieldValue);
  if (!url || url === '') {
    return Promise.resolve([]);
  }
  return fetchFieldValue(url);
};

const buildAutocompleteFieldUrl = (fieldName, fieldValue) => {
	switch (true) {
		case DEVICE42_AUTOCOMPLETE_FIELDS.includes(fieldName): {
			const condition = `id in (${encodeURIComponent(fieldValue.join(','))})`; // We need to fetch the CI name for saved view
			return `/api/_/itam/${ADVANCED_ITAM_FILTER_FIELD_TO_ROUTE_MAP[fieldName]}/autocomplete?advanced=${condition}`;
		}
		default:
			return '';
	}
}

const fetchFieldValue = (url) => {
	return fetch(url)
		.then(response => response.json())
		.then(responseJson => {
			if (responseJson.results && Array.isArray(responseJson.results)) {
				return responseJson.results.map(data => ({
					id: data.id,
					text: data.text
				}));
			}
			return [];
		});
};


export {
	modifiedSearchQuery,
	searchQueryPath,
	fetchFieldValueFromAPI
}


/**
 * Appends query parameters to a relative URL.
 *
 * @param {string} url - The relative URL to which query parameters will be appended.
 * @param {Object} queryHash - An object containing key-value pairs of query parameters to append.
 * @returns {string} - The updated URL with the appended query parameters.
 *
 * @example
 * const url = '/search/autocomplete/requesters';
 * const queryHash = { include_workspaces: 'true', belongs_to_workspace_id: '2' };
 * const result = appendQueryParamsToRelativeUrl(url, queryHash);
 * console.log(result);
 * // Output: '/search/autocomplete/requesters?include_workspaces=true&belongs_to_workspace_id=2'
 */
const appendQueryParamsToRelativeUrl = (url, queryHash) => {
	let newUrl = new URL(url, window.location.origin);

	for (const [key, value] of Object.entries(queryHash)) {
		newUrl.searchParams.append(key, value);
	}

	return newUrl.pathname + newUrl.search;
};

export { 
	appendQueryParamsToRelativeUrl
};

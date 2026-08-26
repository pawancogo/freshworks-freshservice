const URLS = {
	DEPARTMENT_SEARCH: '/search/autocomplete/departments',
	TAGS_SEARCH: '/search/autocomplete/tags',
	SOLUTION_ARTICLES_SEARCH: `/search/solutions?agent_suggest=true&term={searchTerm}`,

	SOLUTION_ARTICLES_SEARCH_PAGE: `${window.location.origin}/search/solutions?term={searchTerm}`,
	CLIENTS_CONTACTS_SEARCH: '/search/autocomplete/requesters'
};

export { URLS };

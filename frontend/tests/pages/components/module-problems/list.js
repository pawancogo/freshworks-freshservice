import { create, isVisible, visitable } from 'ember-cli-page-object';

export default create({
	navigatedToDetailsPage: isVisible('.problem-shimmer-loader-container'),

	visitPage: visitable('/problems'),
	visitPageWithFilter: visitable('/problems/view/:view_id'),
	visitPageWithUnassignedFilterAndDefaultQuery0: visitable('/problems/view/unassigned?default_query=0'),
	visitPageWithAllFilterAndDefaultQuery1: visitable('/problems/view/all?default_query=1&query_hash=%5B%7B"value"%3A"4"%2C"condition"%3A"priority"%2C"type"%3A"default"%2C"operator"%3A"is"%7D%5D'),

	urls: {
		myOpen: '/problems/view/my_open',
		all: '/problems/view/all',
		deleted: '/problems/view/deleted',
		unassigned: '/problems/view/unassigned'
	},
});

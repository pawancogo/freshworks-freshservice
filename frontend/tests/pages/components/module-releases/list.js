import { create, isVisible, visitable } from 'ember-cli-page-object';

export default create({
	navigatedToDetailsPage: isVisible('.change-shimmer-loader-container'),

	visitPage: visitable('/releases'),
	visitPageWithFilter: visitable('/releases/view/:view_id'),
	visitPageWithUnassignedFilterAndDefaultQuery0: visitable('/releases/view/unassigned?default_query=0'),
	visitPageWithAllFilterAndDefaultQuery1: visitable('/releases/view/all?default_query=1&query_hash=%5B%7B"value"%3A"4"%2C"condition"%3A"priority"%2C"type"%3A"default"%2C"operator"%3A"is"%7D%5D'),
	emptyStateExists: isVisible('.ember-table-wrapper #default-state-container .empty-state-msg'),

	urls: {
		myOpen: '/releases/view/my_open',
		all: '/releases/view/all',
		deleted: '/releases/view/deleted',
		unassigned: '/releases/view/unassigned'
	},
});

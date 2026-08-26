import { create, collection } from 'ember-cli-page-object';

export default create({
	scope: '.service-associations-alert',
	items: collection('.itom-associated-alert-list', {
		details: collection('.alert-details', {
			name: {
				scope: '.alert-info a',
			},
		}),
		properties: collection('.alert-properties', {
			state: {
				scope: '.alert-status-data'
			},
			severity: {
				scope: '.alert-severity-indicatior'
			},
		})
	}),
	pagination: {
		scope: '.pagination-nav',
		previous: {
			scope: 'button[data-test-id="previous-btn"]'
		},
		next: {
			scope: 'button[data-test-id="next-btn"]'
		},
		page: collection('ul li .pagination__page')
	},
	viewAll: {
		scope: 'a.view-all'
	}
});

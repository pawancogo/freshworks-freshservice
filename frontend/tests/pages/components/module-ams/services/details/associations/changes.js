import { create, collection } from 'ember-cli-page-object';

export default create({
	items: collection('.itom-associated-change-list', {
		details: collection('.change-info', {
			name: {
				scope: 'a',
			},
		}),
		properties: collection('.change-properties', {
			priority: {
				scope: '.priority-field > span:nth-of-type(2)'
			},
			status: {
				scope: '.change-status-data'
			},
		}),
	}),
	pagination: {
		previous: {
			scope: 'button[data-test-id="previous-btn"]'
		},
		next: {
			scope: 'button[data-test-id="next-btn"]'
		},
		page: collection('ul li .pagination__page')
	}
});

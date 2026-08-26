import { create, collection } from 'ember-cli-page-object';

export default create({
	scope: '.service-associations-incident',
	items: collection('.alert-associated-incident', {
		details: collection('.incident-details-info', {
			name: {
				scope: '.incident-subject span:nth-of-type(2)',
			},
		}),
		properties: collection('.incident-properties', {
			priority: {
				scope: '.priority-field .priority-option'
			},
			status: {
				scope: '.label-value-field:nth-of-type(2) .option-field'
			},
		}),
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
	}
});

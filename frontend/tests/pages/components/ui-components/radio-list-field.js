import {
  create,
	triggerable,
	property,
	collection
} from 'ember-cli-page-object';

export default create({
	scope: '.radio-list-field-wrapper',
	searchInput: {
		scope: '[data-test-field-name="searchTerm"] input',
		triggerKeyup: triggerable('keyup')
	},
	radioFields: collection('.radio-field', {
		inputElement: {
			scope: 'input',
			checked: property('checked')
		},
		labelComponent: {
			scope: '.form-field--label'
		},
		name: {
			scope: '.mw-name'
		},
		publishedStatusPageBadge: {
			scope: '.ember-badge-info'
		},
		duration: {
			scope: '.mw-duration'
		}
	}),
	emptyState: {
		scope: '[data-test-id="radio-list-field-empty-state"]'
	},
	emptyStateSearch: {
		scope: '.empty-states  .empty-state-messages .empty-message'
	}
});

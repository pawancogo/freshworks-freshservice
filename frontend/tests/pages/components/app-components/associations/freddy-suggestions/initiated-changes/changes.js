import { collection, property } from 'ember-cli-page-object';

export default {
	scope: '.module-freddy-suggestions',
	emptyState: {
		scope: '.empty-state-section',
	},
	actionsBar: {
		scope: '.actions-bar',
    selectAll: {
			scope: '.select-all-btn',
			checkbox: {
				scope: 'input[type="checkbox"]',
				indeterminate: property('indeterminate'),
			},
		},
		bulkActions: {
			scope: '.bulk-actions',
			addAsInitiatedChangeBtn: {
				scope: '[data-test-id="add-as-intiated-changes"]',
		},
	},
	},
	listCards: collection('[data-test-id="card-item"]', {
		selectCheckbox: {
			scope: 'input[type="checkbox"]',
			checked: property('checked'),
		},
		link: {
			scope: '[data-test-id="card-item-link"]'
		}
	}),
	showOlderChangesBtn: {
		scope: '.show-older-suggestions',
	},
};

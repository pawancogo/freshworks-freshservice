import { collection, attribute, property } from 'ember-cli-page-object';
const statusServices = {
	statusField: {
		scope: '.ember-power-select-trigger',
		disabled: attribute('aria-disabled'),
		selectedItem: {
			scope: '.ember-power-select-selected-item',
		},
	},
	checkbox: {
		scope: '[data-test-id="input-checkbox"]',
		checked: property('checked')
	},
	name: {
		scope: '[data-test-id="checkbox-label"]',
	},
	statusFilter: {
		scope: '.service-status-ps'
	}
};

export default {
	scope: '.status-pg-service-group',
	emptyState: {
		scope: '.empty-state-messages .hint-text',
	},
	selectAllCheckbox: {
		scope: '#services-select-all-checkbox'
	},
	collapseOrExpandAllButton: {
		scope: '.collapse-expand-btn'
	},
	withServices: {
		scope: '[data-test-id="impacted-services-section"]',
	},
	statusServices: collection('.service-row', statusServices),
	statusGroups: collection('.status-group-accordion', {
		statusServices: collection('.service-row', statusServices),
		checkbox: {
			scope: '>.ui-accordion-item >.ui-accordion-header input',
			checked: property('checked')
		},
	}),
	uiAccordionExpandedCollection: collection('.ui-accordion-item-expanded'),
	collapseExpandButton: {
		scope: '[data-test-id="collapse-expand-button"]',
	},
};

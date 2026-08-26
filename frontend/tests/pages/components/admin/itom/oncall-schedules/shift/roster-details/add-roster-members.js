import { text, collection } from 'ember-cli-page-object';
import { dragSortList } from 'freshservice/tests/pages/components/drag-sort-list';

export default {
	container: {
		scope: '.add-agent-dropdown-container',
		field: {
			scope: '[data-test-field-name="members"]',
		},
		hintText: text('.hint-text'),
		agentDropdown: {
			scope:
				'.add-agent-dropdown-field .ember-basic-dropdown .ember-power-select-trigger',
		},
		secondaryAgentDropdown: {
			scope: '[data-test-id="roster-SECONDARY"] .add-agent-dropdown-field .ember-basic-dropdown .ember-power-select-trigger'
		},
		tertiaryAgentDropdown: {
			scope: '[data-test-id="roster-TERTIARY"] .add-agent-dropdown-field .ember-basic-dropdown .ember-power-select-trigger'
		},
		selectAllBtn: {
			scope:
				'.ember-basic-dropdown-content-wormhole-origin .ember-basic-dropdown-content .agent-before-option-container .btn',
		},
		agentLimit: text('.agent-max-limit-container span'),
		agentList: collection(
			'.ember-basic-dropdown-content-wormhole-origin .ember-basic-dropdown-content .ember-power-select-option'
		),
		addBtn: {
			scope: '.add-agent-btn',
		},
	},
	customLabel: text('.roster-custom-label'),
	savedAgentList: {
		scope: '[data-test-id="agents-list-test"]',
		hintText: text('.hint-text'),
		items: collection('.dragSortItem', {
			removeBtn: {
				scope: '.remove-agent',
			},
			agentName: text('.agent-name'),
		}),
		lib: { ...dragSortList({}, '.handle'), scope: '.dragSortList' },
	},
};

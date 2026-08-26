import { property, isVisible } from 'ember-cli-page-object';
import MultiSelectPageObject from 'freshservice/tests/pages/components/ui-components/multi-select-groups-as-tabs';

export default {
	...MultiSelectPageObject,
	groupsTab: {
		scope: '[data-test-id="agentGroups-tab"]',
		isSelected: property(
			'aria-selected',
			'[data-test-id="agentGroups-tab"]',
			{},
			{
				resetScope: true,
			}
		),
	},
	agentsTab: {
		scope: '[data-test-id="agents-tab"]',
	},
	usersTab: {
		scope: '[data-test-id="users-tab"]',
	},
	noOptionsMessageShown: isVisible(
		'.ember-power-select-options .ember-power-select-option--no-matches-message'
	),
};

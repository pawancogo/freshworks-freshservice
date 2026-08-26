import {
	text,
	collection,
	create,
	property
} from 'ember-cli-page-object';
import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { selectChoose, selectSearch } from 'ember-power-select/test-support/helpers'

export const SELECTORS = {
	FILTER_BTN: '[data-test-btn="filter"]',
	APPLY_FILTER_BTN: '[data-test-btn="apply-filter"]',
	CLEAR_FILTER_BTN: '[data-test-btn="clear-filter"]',
	POWER_SELECT_SEARCH: '.filter-inner-container',
	FILTER_INDICATOR: '.filter-indicator',
	ACTIVITIES_CONTAINER: '.fs-tl',
	ACTIVITY_ITEM: '.fs-tl-item.fs-tl-item-marker',
}

export default create({
	title: text('h1'),
	filterBtn: {
		scope: SELECTORS.FILTER_BTN,
	},
	filterIndicator: {
		scope: SELECTORS.FILTER_INDICATOR,
	},
	applyFilter: {
		scope: SELECTORS.APPLY_FILTER_BTN,
		isDisabled: property('disabled')
	},
	clearFilter: {
		scope: SELECTORS.CLEAR_FILTER_BTN,
		isDisabled: property('disabled')
	},
	selectIntegration: async function (searchTerm) {
		await basicDropdownClickTrigger();
		await selectChoose(SELECTORS.POWER_SELECT_SEARCH, searchTerm);
	},
	searchAndSelectIntegration: async function (searchTerm) {
		await basicDropdownClickTrigger();
		await selectSearch(SELECTORS.POWER_SELECT_SEARCH, searchTerm.slice(0, searchTerm.length / 2));
		await selectChoose(SELECTORS.POWER_SELECT_SEARCH, searchTerm);
	},
	activitiesContainer: {
		scope: SELECTORS.ACTIVITIES_CONTAINER,
		activities: collection(SELECTORS.ACTIVITY_ITEM)
	}
});

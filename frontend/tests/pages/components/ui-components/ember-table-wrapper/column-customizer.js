import {
	create,
	fillable,
	text,
	property,
	clickable,
	count,
	hasClass,
	collection,
	is,
	focusable,
} from 'ember-cli-page-object';

import { click } from '@ember/test-helpers';

export const selectors = {
	headerInput: '.ember-form.search-headers input',
	headers: 'fieldset > ul.module-table-selection-headers > li',
	selectedHeader: '.module-table-selected-headers ul.drag-column-list li',
	firstHeader:
		'fieldset > ul.module-table-selection-headers > li:first-child label',
	firstHeaderCheckbox:
		'fieldset > ul.module-table-selection-headers > li:first-child input[type="checkbox"]',
	lastHeaderFreezeBtn:
		'.module-table-selected-headers ul li:last-child .freeze-column, .module-table-selected-headers ul li:last-child .frozen-column',
	firstNestedHeaderFreezeBtn:
		'.module-table-selected-headers ul li div.module-table-nested-children-selected-header .freeze-column, .module-table-selected-headers ul li div.module-table-nested-children-selected-header .frozen-column',
	updateBtn: '.column-customizer-footer-buttons button:nth-child(2)',
	closeBtn: '.column-customizer-footer-buttons button:first-child',
	inActiveViewBtn:
		'.column-customizer-table-preference-wrapper .table-view-preference .table-view-type:not(.active) input[type="radio"]',
	activeView:
		'.column-customizer-table-preference-wrapper .table-view-preference .table-view-type.active label',
	selectedSecondHeader:
		'.module-table-selected-headers ul.drag-column-list li:nth-child(2) button.handle',
	topIndicator: '.focus-indicator-top',
	bottomIndicator: '.focus-indicator-bottom',
	activeViewBtn: '.table-view-type.active input',
	frozenColumn:'.is-fixed-left',
};

export default create({
	openColumnCustomizer: clickable('[data-test-id="column-customizer-btn"]'),
	freezeColumn: function(scope) {
		click(`[data-test-id="column-action-for-${scope}"]`);
	},
	fillSearchHeader: fillable(selectors.headerInput),
	firstHeaderText: text(selectors.firstHeader, { at: 0 }),
	isFirstHeaderChecked: property('checked', selectors.firstHeaderCheckbox),
	clickFirstHeaderCheckbox: clickable(selectors.firstHeaderCheckbox, { at: 0 }),
	isLastHeaderFrozen: hasClass('frozen-column', selectors.lastHeaderFreezeBtn),
	clickLastHeaderFreezeBtn: clickable(selectors.lastHeaderFreezeBtn),
	clickUpdateBtn: clickable(selectors.updateBtn),
	isNestedHeadersCheckedwithMainHeader: is(
		':checked',
		selectors.firstHeaderCheckbox,
		{
			multiple: true,
		}
	),
	clickFirstNestedHeaderCheckbox: clickable(selectors.firstHeaderCheckbox, {
		at: 1,
	}),
	isFirstNestedHeaderChecked: property(
		'checked',
		selectors.firstHeaderCheckbox,
		{
			at: 1,
		}
	),
	headersCount: count(selectors.headers),
	clickInActiveViewBtn: clickable(selectors.inActiveViewBtn),
	selectedHeaders: collection(selectors.selectedHeader, {
		label: text('span.ellipsis'),
	}),
	clickCloseBtn: clickable(selectors.closeBtn),
	clickNestedFreezebtn: clickable(selectors.firstNestedHeaderFreezeBtn),
	isNestedHeaderFrozen: hasClass(
		'frozen-column',
		selectors.firstNestedHeaderFreezeBtn
	),
	activeViewText: text(selectors.activeView),
	focusTopIndicator: focusable(selectors.topIndicator),
	focusBottomIndicator: focusable(selectors.bottomIndicator),
	frozenColumnslist : collection(selectors.frozenColumn)
});

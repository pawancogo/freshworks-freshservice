import {
  create, isVisible, collection, text, clickable, hasClass, property, attribute
} from 'ember-cli-page-object';
import { findMany } from 'ember-cli-page-object/extend';
import { find } from "@ember/test-helpers";

const SELECTORS = {
	'LIST_TITLE': '[data-test-id="list-title"]',
	'COLUMN': '[data-test-id="column-container"]',
	'COLUMN_TITLE': '[data-test-id="column-title"]',
	'COLUMN_ICON': '.column-header svg',
	'FOOTER': '[data-test-id="list-footer"]',
	'ROWS_WRAPPER': '[data-test-id="rows-wrapper"]',
	'ROW': '[data-test-id="row-container"]',
	'ROW_TITLE': '[data-test-id="row-title"]',
	'BUTTON_ROW': '[data-test-id="button-row"]',
	'LOADING_MESSAGE': '[data-test-id="loading-message"]',
	'EMPTY_MESSAGE': '[data-test-id="empty-message"]',
	'ERROR_MESSAGE': '.empty-state .empty-message',
	'CHECKBOX_ROW': '[data-test-id="checkbox-row"]',
	'CHECKBOX_INPUT': '[data-test-id="checkbox-input"]'
}

function innerHTML(selector, options = {}) {
  return {
    isDescriptor: true,

    get() {
      const elements = findMany(this, selector, options);
			return elements[0]?.innerHTML.trim();
    }
  };
}

export default create({
	titleText: text(SELECTORS.LIST_TITLE),
	columns: collection(SELECTORS.COLUMN, {
		title: text(SELECTORS.COLUMN_TITLE),
		isIconVisible: isVisible(SELECTORS.COLUMN_ICON),
		classList: attribute('class'),
		emptyMessage:{
			scope: SELECTORS.EMPTY_MESSAGE,
			text: text(),
			isVisible: isVisible()
		},
		errorMessage: text(SELECTORS.ERROR_MESSAGE),
		loadingMessage: text(SELECTORS.LOADING_MESSAGE),
		rowsHTML: innerHTML(SELECTORS.ROWS_WRAPPER),
		rows: collection(SELECTORS.ROW, {
			button: {
				scope: SELECTORS.BUTTON_ROW,
				title: text(), 
				click: clickable(),
				hasActiveClass: hasClass('active')
			},
			checkbox: {
				scope: SELECTORS.CHECKBOX_ROW,
				title: text(SELECTORS.ROW_TITLE),
				input: {
					scope: SELECTORS.CHECKBOX_INPUT,
					click: clickable(),
					isChecked: property('checked')
				}
			}
		}),
	}),
	rows: collection(SELECTORS.ROW, {
		button: {
			scope: SELECTORS.BUTTON_ROW,
			title: text(),
			titleAttr: attribute('title'),
			click: clickable(),
			hasActiveClass: hasClass('active')
		},
		checkbox: {
			scope: SELECTORS.CHECKBOX_ROW,
			title: text(SELECTORS.ROW_TITLE),
			titleAttr: attribute('title', SELECTORS.ROW_TITLE),
			input: {
				scope: SELECTORS.CHECKBOX_INPUT,
				click: clickable(),
				isChecked: property('checked')
			}
		}
	}),
	footerHTML: ()=> find(SELECTORS.FOOTER).innerHTML.trim()
});

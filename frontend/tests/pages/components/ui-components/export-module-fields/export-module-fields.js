import { DEFAULT_SELECTED_FIELDS, EXPORT_FORMAT_TYPES } from "freshservice/constants/common/export_module_fields";

import { clickable, clickOnText, create, isVisible, count, text, is } from 'ember-cli-page-object';

export default create({
		scope: ".export-fields-modal",
		hasExportAdditionalInfo: isVisible('[data-test-id=export-additional-info]'),
		selectedView: text('[data-test-id=selected-view-name]'),
		form: {
				exists: isVisible('[data-test-id="export-module-fields"]'),
				hasFieldExportFormat: count('[data-test-field-name="export_format"]'),
				hasFieldStatusDropdown: isVisible('[data-test-id="status-dropdown"]'),
				hasFieldRangeDropdown: isVisible('[data-test-id="range-dropdown"]'),
				hasFieldDateRange: isVisible('[data-test-field-name="dateRange"]'),
				hasFieldSelectAll: isVisible('[data-test-id="select-all-fields"]'),
				hasStartDateField: isVisible('[data-test-id="start_date"]'),
				hasEndDateField: isVisible('[data-test-id="end_date"]'),
				areDefaultExportsChecked: (module) => is(
						':checked',
						Object.keys(DEFAULT_SELECTED_FIELDS[module]).reduce(((acc, cur, index) => {
								acc += (index ? ", ": "") + `[data-test-field-name="${cur}"] input`
								return acc;
						}), ''),
						{ multiple: true, scope: '.export-module-fields' }
				),
				areAllExportsChecked: is(
						':checked',
						`.form-field input`,
						{ multiple: true, scope: '.export-module-fields' }
				),
				clickSelectAll: clickOnText('[data-test-id="select-all-fields"] label'),
				clickCategoryField: clickOnText('[data-test-field-name="category"] label'),
				isCategoryFieldChecked: is(':checked', '[data-test-field-name="category"] input'),
				areCategoryNestedFieldChecked: is(
						':checked',
						'[data-test-field-name="sub_category"] input, [data-test-field-name="item_category"] input',
						{ multiple: true, scope: '.export-module-fields' }
				),
				clickANestedCategory: clickOnText('[data-test-field-name="item_category"] label'),
				readSelectedCountText: text('[data-test-id="selected-count"]'),
				countAllExportFields: count('[data-test-id="export-module-fields"] .form-field'),
				clickCancel: clickable('[data-test-id="modal-cancel"]'),
				performExport: clickable('[data-test-id="export-form-submit"]'),
				disabledExport: is(':disabled', '[data-test-id="export-form-submit"]'),
				isSubjectFieldChecked: is(':checked', '[data-test-field-name="subject"] input'),
				checkExportFormatExcel: clickable(`[data-test-field-name="export_format"] [value="${EXPORT_FORMAT_TYPES[1].id}"]`),
		}
});

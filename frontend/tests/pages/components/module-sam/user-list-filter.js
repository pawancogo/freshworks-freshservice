import {
	create,
	isVisible,
	collection,
	clickable, text
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	// table cells
	USER_FILTER:"[data-test-id='sam-user-filter']",
	FILTER_APPLY_BTN: "[data-test-id='btn-filter-apply']",
	FILTER_RESET_BTN: "[data-test-id='btn-filter-reset']",
	LICENSE_TYPE_DROPDOWN: "[data-test-field-name=license_type]",
	DEPARTMENT_DROPDOWN: "[data-test-field-name=department_id]",
	STATE_DROPDOWN: "[data-test-field-name=state]",
	LICENSE_TYPE_VALUES: "[data-test-field-name=license_type] li",
	SELECT_SOURCE_DROPDOWN: "[data-test-field-name=source] .ember-basic-dropdown",
	BOX_ADDITIONAL_COLUMN_ROLE_DROPDOWN: "[data-test-field-name=role] .ember-basic-dropdown",
	BOX_ADDITIONAL_COLUMN_ROLE_DROPDOWN_OPTIONS: "[data-test-field-name=role] .ember-power-select-option",
	BOX_ADDITIONAL_COLUMN_ROLE_DROPDOWN_SELECTED_OPTION_VALUE: "[data-test-field-name=role] .ember-power-select-multiple-option"

};

export default create({
	// visible
	isUserFilterVisible: isVisible(SELECTORS.USER_FILTER),
	isLicenseTypeDropdownVisible: isVisible(SELECTORS.LICENSE_TYPE_DROPDOWN),
	isStateFilterVisible: isVisible(SELECTORS.STATE_DROPDOWN),

	// collections
	licenseTypeValues: collection(SELECTORS.LICENSE_TYPE_VALUES),

	//text
	boxAdditionalColumnRoleDropdownValue: text(SELECTORS.BOX_ADDITIONAL_COLUMN_ROLE_DROPDOWN_SELECTED_OPTION_VALUE),

	// clickables
	clickFilterApply: clickable(SELECTORS.FILTER_APPLY_BTN),
	clickResetFilter: clickable(SELECTORS.FILTER_RESET_BTN),
	clickBoxAdditionalColumnRoleDropdownOptions: clickable(SELECTORS.BOX_ADDITIONAL_COLUMN_ROLE_DROPDOWN_OPTIONS),

	// selectors
	sourceDropdown: SELECTORS.SELECT_SOURCE_DROPDOWN,
	departmentDropdown: SELECTORS.DEPARTMENT_DROPDOWN,
	boxAdditionalColumnRoleDropdown: SELECTORS.BOX_ADDITIONAL_COLUMN_ROLE_DROPDOWN
});

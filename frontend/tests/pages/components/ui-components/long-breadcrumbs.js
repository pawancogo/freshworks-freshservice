import { create, collection, text, isPresent, isVisible, clickable } from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	BC_ITEMS         : '.long-breadcrumbs .breadcrumb-item',
	BC_DROPDOWN      : '.long-breadcrumbs .ember-basic-dropdown',
	BC_DD_TRIGGER    : '.long-breadcrumbs .ember-basic-dropdown-trigger',
	BC_DD_CONTENT    : '.long-breadcrumbs .ember-basic-dropdown-content',
	BC_DD_BREADCRUMB : '.long-breadcrumbs .ember-basic-dropdown-content .breadcrumb-item',

};

export default create({
	BreadCrumbs              : collection(SELECTORS.BC_ITEMS),
	isDropdownVisible        : isPresent(SELECTORS.BC_DROPDOWN),
	isDropdownContentVisible : isVisible(SELECTORS.BC_DD_CONTENT),
	dropdownContentText      : text(SELECTORS.BC_DD_CONTENT),

	clickBreadCrumb   : clickable(SELECTORS.BC_ITEMS),
	openDropdown      : clickable(SELECTORS.BC_DD_TRIGGER),
	clickDDBreadCrumb : clickable(SELECTORS.BC_DD_BREADCRUMB),
});

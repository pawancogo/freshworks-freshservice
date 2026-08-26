import {
	create,
	clickable,
	text,
	isVisible
} from 'ember-cli-page-object';

const SELECTORS = {
	modal: '.task-global-search-filter-modal',
	modalHeader: '.ember-modal-header h2',
	viewQueryForm: '.module-view-query-form',
	applyFilterBtn: '.module-view-query-form-submit',
	closeModalBtn: '[data-test-id="ember-modal-close"]',
	parentStatusIdField: '[data-test-field-name="parent_status_id"]'
};

export default create({
	isModalVisible: isVisible(SELECTORS.modal),
	modalHeaderText: text(SELECTORS.modalHeader),
	
	// View query form
	isViewQueryFormVisible: isVisible(SELECTORS.viewQueryForm),
	
	// Form fields
	isParentStatusIdVisible: isVisible(SELECTORS.parentStatusIdField),
	
	// Actions
	clickApplyFilter: clickable(SELECTORS.applyFilterBtn),
	clickCloseModal: clickable(SELECTORS.closeModalBtn)
});

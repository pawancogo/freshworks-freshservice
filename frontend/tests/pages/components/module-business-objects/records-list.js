import { create, isVisible, clickable, collection, text, hasClass, property, clickOnText } from 'ember-cli-page-object';

export default create({
	isDeleteRecordsBtnVisible: isVisible('[data-test-id="bo-delete-records"]'),
	clickDeleteBtn: clickable('[data-test-id="bo-delete-records"]'),
	isAddRecordsBtnVisible: isVisible('[data-test-id="bo-add-records-btn"]'),
	clickAddRecordsBtn: clickOnText('[data-test-id="bo-add-records-btn"]'),
	isImportRecordsBtnVisible: isVisible('[data-test-id="bo-import-records-btn"]'),
	clickImportBtn: clickable('[data-test-id="bo-import-records-btn"]'),
	isExportRecordsBtnVisible: isVisible('[data-test-id="bo-export-records-btn"]'),
	clickExportBtn: clickable('[data-test-id="bo-export-records-btn"]'),
	isRecordsTableVisible: isVisible('[data-test-id="bo-records-table"]'),
	recordsImportModal: { scope: '.import-modal-dialog' },
	recordsExportModal: {
		scope: '.bo-records-export-modal',
		enableLookupCheckbox: clickable('[data-test-id="export-object-records"] label'),
		clickSubmit: clickable('[data-test-id="modal-submit"]')
	},
	recordsDeleteModal: {
		scope: '.bo-records-delete-modal',
		titleText: text('#modal-title'),
		bodyText: text('.ember-modal-body'),
		isCancelBtnVisible: isVisible('[data-test-id="modal-cancel"]'),
		isSubmitBtnVisible: isVisible('[data-test-id="modal-submit"]'),
		clickDelete: clickable('[data-test-id="modal-submit"]'),
	},
	isRecordsFormModalVisible: isVisible('.bo-records-form-dialog'),
	headingCells: collection('[data-test-id="bo-records-table"] .lt-head .lt-column'),
	pageNavWrapper: {
		scope: '[data-test-id="lt-page-nav"]',
		isPrevDisabled: property('disabled', '[data-test-id="pageNavPrev"]'),
		isNextDisabled: property('disabled', '[data-test-id="pageNavNext"]'),
		clickPrev: clickable('[data-test-id="pageNavPrev"]'),
		clickNext: clickable('[data-test-id="pageNavNext"]')
	},
	objectRows: collection('[data-test-id="bo-records-table"] .lt-row', {
		cells: collection('.lt-cell', {
			hasSelectRowCheckbox: hasClass('table-checkbox-label', 'label'),
			checkSelectRowCheckbox: clickable('.table-checkbox-label'),
		}),
	}),
});

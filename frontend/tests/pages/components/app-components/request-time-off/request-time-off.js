import {
	create,
	clickable,
	collection,
	text,
	triggerable
} from 'ember-cli-page-object';

const SELECTORS = {
	timeOffEntryEle : '.request-time-off-modal .rto-card',
	actionBtn: '.request-time-off-modal .rto-card .action-btn .ember-basic-dropdown-trigger',
	cardDeleteBtn: '.rto-card button[data-test-id="delete-btn"]',
	cardEditBtn: '.rto-card button[data-test-id="edit-btn"]',
	confirmDeleteBtn: '.request-time-off-modal .delete-confirmation-modal button[data-test-id="cancel-confirmation-submit"]',
	addRtoBtn: '.request-time-off-modal .ember-modal-header .rto-btn',
	reqCheckBox: '.request-time-off-modal .form-fields .req-for-checkbox[data-test-field-name="isReqFor"] input',
	reqSelector: '[formserv-field-name="reqFor"]',
	reqSelectorTrigger: '[formserv-field-name="reqFor"] .ember-power-select-trigger',
	reqSelectorOptions: '[formserv-field-name="reqFor"] .ember-power-select-option',
	saveBtn: '.request-time-off-modal .ember-modal-footer #add-time-off-actions .form-button--submit',
	formCancelBtn: '.request-time-off-modal .ember-modal-footer #add-time-off-actions button[data-test-id="cancel-btn"]'
}

export default create({
	timeOffEntries: collection(SELECTORS.timeOffEntryEle, {
		hoverContent: triggerable('mouseenter', '')
	}),
	clickActionBtn: clickable(SELECTORS.actionBtn),
	clickDltBtn: clickable(SELECTORS.cardDeleteBtn),
	clickDltConfirmBtn: clickable(SELECTORS.confirmDeleteBtn),
	clickAddRtoBtn: clickable(SELECTORS.addRtoBtn),
	checkReqFor: clickable(SELECTORS.reqCheckBox),
	reqSelector: SELECTORS.reqSelector,
	reqSelectorTrigger: clickable(SELECTORS.reqSelectorTrigger),
	reqSelectorOptions: collection(SELECTORS.reqSelectorOptions, {
		text: text()
	}),
	clickSave: clickable(SELECTORS.saveBtn),
	clickEdit: clickable(SELECTORS.cardEditBtn),
	clickCancelBtn: clickable(SELECTORS.formCancelBtn)
})

import { create, isVisible, clickable, hasClass, attribute, fillable } from 'ember-cli-page-object';

const SELECTORS = {
	APPROVAL_ACTIONS_COMPONENT: '[data-test-id="approval-actions-container"]',
	
	APPROVE_BTN: '[data-test-id="approve-btn"]',
	REJECT_BTN: '[data-test-id="reject-btn"]',
	
	REMARK_FORM: '[data-test-id="remark-container"]',

	REMARK_REQUIRED: '[data-test-id="remark-container"] .remark-required',

	REMARK_INPUT: '[data-test-id="remark-input"]',

	REMARK_FORM_CANCEL_BTN: '[data-test-id="remark-cancel-btn"]',
	REMARK_FORM_SUBMIT_BTN: '[data-test-id="remark-submit-btn"]'
};

export default create({
	SELECTORS: SELECTORS,
	
	approvalActionsExists: isVisible(SELECTORS.APPROVAL_ACTIONS_COMPONENT),
	
	approveBtnExists: isVisible(SELECTORS.APPROVE_BTN),
	rejectBtnExists: isVisible(SELECTORS.REJECT_BTN),
	
	clickApproveBtn: clickable(SELECTORS.APPROVE_BTN),
	clickRejectBtn: clickable(SELECTORS.REJECT_BTN),

	clickCancelBtn: clickable(SELECTORS.REMARK_FORM_CANCEL_BTN),
	clickSubmitBtn: clickable(SELECTORS.REMARK_FORM_SUBMIT_BTN),

	fillRemark: fillable(SELECTORS.REMARK_INPUT),

	submitBtnDisabled: attribute('disabled', SELECTORS.REMARK_FORM_SUBMIT_BTN),
	
	remarkFormOpen: isVisible(SELECTORS.REMARK_FORM),
	remarkIsMandated: hasClass('mandated', SELECTORS.REMARK_REQUIRED),
	
});

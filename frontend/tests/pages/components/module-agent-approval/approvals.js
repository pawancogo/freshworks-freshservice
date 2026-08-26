import { create,
	isVisible,
	hasClass,
	clickable,
    text } from 'ember-cli-page-object';
    

const APPROVALS = {
    APPROVE: '[data-test-id="approve-button"]',
    REJECT: '[data-test-id="reject-button"]',
    SAVE: '[data-test-id="save"]',
    CANCEL: '[data-test-id="cancel"]',
    ALLAPPROVALS: '#approvals-view-list-menu-trigger',
    SRAPPROVALS: '[data-test-id="approvals-item-ticket"]',
    CHANGEAPPROVALS: '[data-test-id="approvals-item-change"]',
    TABSELECTION: '[data-test-id="approval-tabs-view"]',
    REMARKSSECTION: '[data-test-id="remarks-section"]',
    APPROVALTAB: '[data-test-id="approval-tabs-view"] .tabs__items  a',
    PENDINGAPPROVALS: '[data-test-id="pending-approvals"]',
    HISTORICAPPROVALS:'[aria-controls="historical_approvals"]',
    BURGERMENU : '.approvals-menu-list-container button'
}

export default create({
	approve: clickable(APPROVALS.APPROVE),
    reject: clickable(APPROVALS.REJECT),
    save: clickable(APPROVALS.SAVE),
    cancel: clickable(APPROVALS.CANCEL),
    allApprovals: text(APPROVALS.ALLAPPROVALS),
    sRApprovals: clickable(APPROVALS.SRAPPROVALS),
    changeApprovals: clickable(APPROVALS.CHANGEAPPROVALS),
    tabSelection: clickable(APPROVALS.TABSELECTION),
    remarksSection: isVisible(APPROVALS.REMARKSSECTION),
    pendingApproval: clickable(APPROVALS.PENDINGAPPROVALS),
    approvableTab: clickable(APPROVALS.APPROVALTAB),
    historicApproval: clickable(APPROVALS.HISTORICAPPROVALS),
    checkActiveClass: hasClass('active', APPROVALS.HISTORICAPPROVALS ),
    burgerMenu: clickable(APPROVALS.BURGERMENU)
});

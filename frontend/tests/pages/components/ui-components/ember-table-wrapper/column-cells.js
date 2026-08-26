import { text, create, clickable, count, isVisible, hasClass, property, focusable, blurrable, triggerable } from 'ember-cli-page-object';

let hoverTooltip = '.group-agent-result';

export default create({
	slaStatusCellText: text('[data-test-id="sla-status-cell"]'),
	statusCellText: text('[data-test-id="state-cell"]'),
	subjectCellText: text('.subject-cell'),
	subjectCell: {
		click: clickable('.subject-cell'),
	},
	refreshIconExists: count('.auto-update-icon'),
	workspaceName: text('[data-test-id="ws-name"]'),
	selectRowCheckBoxExists: isVisible('[data-test-id="checkbox-cell"]'),
	selectRowCheckBoxIsChecked: property('checked', '[data-test-id="checkbox-cell"] input'),
	selectRowCheckBoxIsDisabled: property('disabled', '[data-test-id="checkbox-cell"] input'),
	dateCellText: text('[data-test-id="date-cell"]'),
	sortableExists: isVisible('[data-test-id="sort-toggle"]'),
	sortOrder: {
		isAsc: hasClass('is-ascending', '[data-test-id="sort-indicator"]'),
		isDesc: hasClass('is-descending', '[data-test-id="sort-indicator"]'),
		canSort: hasClass('', '[data-test-id="sort-indicator"]')
	},
	requesterCard: {
		isEmpty: isVisible('[data-test-id="no-agent"]'),
		exists: isVisible('[data-test-id="requester-card-wrapper"]'),
		open: focusable('[data-test-id="requester-card-wrapper"]'),
		close: blurrable('[data-test-id="requester-card-wrapper"]'),
		locationPath: text('[data-test-id="location-path"]'),
		contentExists: isVisible('.requester-card-content'),
		closeViaKey: triggerable('.requester-card-info'),
		openCard: triggerable('mouseenter', '[data-test-id="requester-card-wrapper"] div div'),
		closeCard: triggerable('mouseleave', '[data-test-id="requester-card-wrapper"] div div')
	},
	subjectCard: {
		exists: isVisible('[data-test-id="subject-card-wrapper"]'),
		contentExists: isVisible('.subject-card-content.ember-tooltip-show'),
		emailDeliveryFailedBannerExists: isVisible('.email-delivery-failed'),
		emailDeliveryFailedBannerText: text('.email-delivery-failed'),
		emailDeliveryFailedIconExists: isVisible('[data-test-id="email-delivery-failed-icon"]'),
		closeViaKey: triggerable('.subject-card-info'),
		footerExists: isVisible('.quick-reply-note')
	},
	assignTo: {
		groupTabVisibility: isVisible('[data-test-id="group-tab-id-tab"]'),
		pressEscape: triggerable('keydown', '.agent-group-content', { eventProperties: { keyCode: 27, code: 'Escape' } }),
		pressTab: triggerable('keydown', '.agent-group-item', { eventProperties: { keyCode: 9 } }),
		pressEscape1: triggerable('keydown', '.basic-dropdown-item', { eventProperties: { keyCode: 27, code: 'Escape' } }),
		pressShiftTab: triggerable('keydown', '.basic-dropdown-item', { eventProperties: { keyCode: 9, shiftKey:true } }),
		showHoverTooltip: triggerable('mouseenter', hoverTooltip),
		focusNestedField: triggerable('focus', '.basic-dropdown-item'),
		agentGroupTrigger: '.agent-group-trigger',
		dropdownArrowRight: '.dropdown-arrow-right',
		assignBtn: '.assign-btn',
		assignBtnTrigger: '.assign-btn-trigger',
		buttonListItem: '.btn-list-item',
		agentGroupContentBody: '.agent-group-content-body',
		agentGroupContent: '.agent-group-content',
		agentGroupSearchInput: '.agent-group-search-input',
		agentGroupItem: '.agent-group-item',
		basicDDOne: '.basic-dropdown-item:nth-child(1)',
		basicDDTwo: '.basic-dropdown-item:nth-child(2)',
		groupTab: '.group-tab .tab-title.has-content-count',
		agentTab: '.agent-tab .tab-title.has-content-count',
		nestedAgentGroup: '.nested-agent-group-content',
		groupTrigger: '.group-trigger',
		agentEllipsis: '.agent-ellipsis',
		basicDDItem: '.basic-dropdown-item',
		clickAssignUsingPolicyBtn: clickable('.assign-using-policy-btn.ember-power-select-option')
	}
});

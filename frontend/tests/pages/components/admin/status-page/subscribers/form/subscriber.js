import {
	clickable,
	collection,
	create,
	fillable,
	isPresent,
	property,
	triggerable,
	text,
	attribute,
} from 'ember-cli-page-object';

const FORM_SCOPE = '.status-pg-subscribers-form';

const SELECTORS = {
	EMAIL_INPUT: '.subscriber-email input',
	SAVE_BUTTON: '[data-test-id="manage-subscribers-save-button"]',
	TITLE: '[data-test-id="status-new-title"]',
	CANCEL_BUTTON: '.btn.btn-secondary',
	SERVICE_GROUP: '.status-pg-service-group',
	EMPTY_STATE: '.empty-state-messages .hint-text',
	EMPTY_STATE_LINK: '.add-service-link',
	SERVICE_SELECT_ALL: '#services-select-all-checkbox',
	SERVICE_CHECKBOX: '.service-list-container input[type="checkbox"]',
	VERIFICATION_TOGGLE: '[data-test-id="send-verification-email-toggle"]',
	SUBSCRIBERS_LINK: '.breadcrumb[data-test-id="breadcrumb"]',
	INTERNAL_CONFIRM_MODAL: '.cancel-confirmation-modal',
	STAKEHOLDER_TOGGLE: '.toggle-stakeholder-container',
	CONFIRM_MODAL: '.ember-modal-confirm',
	UNVERIFIED_STATUS_BADGE: '.ember-badge.ember-badge-error',
	REQUESTER_GROUP_FIELD: '.subscriber-requester-group-field',
	AGENT_GROUP_FIELD: '.subscriber-agent-group-field',
	STAKEHOLDER_INFO_BANNER: '.fs-alert',
	GROUP_ALERT: '.group-alert',
};

/** Full selector for `typeInSearch` / `clickTrigger` (ember-power-select expects the field container scope). */
export const REQUESTER_GROUP_AUTOCOMPLETE_SCOPE =
	`${FORM_SCOPE} ${SELECTORS.REQUESTER_GROUP_FIELD}`;

export default create({
	scope: FORM_SCOPE,
	title: text(SELECTORS.TITLE),
	typeOfSubscriber: text('.type-of-subscriber'),
	emailInput: {
		scope: SELECTORS.EMAIL_INPUT,
		isPresent: isPresent(),
		maxLength: attribute('maxlength'),
		fill: fillable(),
		blur: triggerable('blur'),
	},
	emailValue: property('value', SELECTORS.EMAIL_INPUT),
	emailError: text('.subscriber-email .form-field--errors'),
	saveButton: clickable(SELECTORS.SAVE_BUTTON),
	saveButtonDisabled: property('disabled', SELECTORS.SAVE_BUTTON),
	cancelButton: clickable(SELECTORS.CANCEL_BUTTON),
	serviceGroup: {
		scope: SELECTORS.SERVICE_GROUP,
		hasValidationError: isPresent('.fs-alert'),
		emptyState: {
			scope: SELECTORS.EMPTY_STATE,
			text: text(),
			isPresent: isPresent(),
			link: {
				scope: SELECTORS.EMPTY_STATE_LINK,
				isPresent: isPresent(),
				click: clickable(),
			},
		},
		selectAllCheckbox: {
			scope: SELECTORS.SERVICE_SELECT_ALL,
			isVisible: isPresent(),
			checked: attribute('checked'),
			click: clickable(),
		},
		serviceCheckboxes: collection(SELECTORS.SERVICE_CHECKBOX, {
			isChecked: property('checked'),
			label: text('label'),
			click: clickable(),
		}),
	},
	verificationToggle: {
		scope: SELECTORS.VERIFICATION_TOGGLE,
		isVisible: isPresent(),
		isChecked: property('checked', 'input[type="checkbox"]'),
		toggle: clickable('input[type="checkbox"]'),
	},
	stakeholderDescription: text('.toggle-stakeholder-description'),
	stakeholderAlertContent: {
		scope: '.fs-alert .content',
		isPresent: isPresent(),
	},
	stakeholderToggle: {
		scope: SELECTORS.STAKEHOLDER_TOGGLE,
		isPresent: isPresent(),
		isChecked: property('checked', 'input'),
		toggle: clickable('input'),
	},
	stakeholderConfirmModal: {
		resetScope: true,
		scope: SELECTORS.CONFIRM_MODAL,
		isPresent: isPresent(),
		confirm: clickable('[data-test-id="modal-submit"]'),
		cancel: clickable('[data-test-id="modal-cancel"]'),
	},
	internalOnlyConfirmation: {
		resetScope: true,
		scope: SELECTORS.INTERNAL_CONFIRM_MODAL,
		isVisible: isPresent(),
		message: text('.ember-modal-body'),
		confirm: clickable('[data-test-id="modal-submit"]'),
		cancel: clickable('[data-test-id="modal-cancel"]'),
	},
	unverifiedStatusBadge: {
		scope: SELECTORS.UNVERIFIED_STATUS_BADGE,
		isPresent: isPresent(),
	},
	requesterGroupField: {
		scope: SELECTORS.REQUESTER_GROUP_FIELD,
		isPresent: isPresent(),
		trigger: clickable('.ember-power-select-trigger'),
		selectedValue: text('.ember-power-select-selected-item'),
	},
	requesterGroupOptions: {
		resetScope: true,
		scope: '.ember-power-select-options',
		isPresent: isPresent(),
		options: collection('.ember-power-select-option', {
			text: text(),
			click: clickable(),
		}),
	},
	agentGroupField: {
		scope: SELECTORS.AGENT_GROUP_FIELD,
		isPresent: isPresent(),
	},
	stakeholderInfoBanner: {
		scope: SELECTORS.STAKEHOLDER_INFO_BANNER,
		isPresent: isPresent(),
	},
	groupAlert: {
		scope: SELECTORS.GROUP_ALERT,
		isPresent: isPresent(),
	},
});

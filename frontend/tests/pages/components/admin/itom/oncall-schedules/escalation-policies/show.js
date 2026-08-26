import { collection, text } from 'ember-cli-page-object';
import CONDITIONS_CONTAINER from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/escalation-policies/show/form/conditions';
import ESCALATION_PATH from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/escalation-policies/show/form/escalation-paths';
import STAKEHOLDER from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/escalation-policies/show/form/stakeholder';

const PHONE_BANNER = {
	scope: '.phone-notification-banner',
	msg: text('span'),
	link: {
		scope: '.update_contact_link',
	},
};

export default {
	header: {
		title: text('[data-test-id="ep-form-title"]'),
		setupLink: {
			scope: '[data-test-id="ep-setup-link"]',
		},
	},
	name: {
		scope: '[data-test-field-name="name"]',
		input: {
			scope: 'input',
		},
		error: text('.form-field--errors'),
	},
	shifts: {
		scope: '[data-test-field-name="shiftIds"]',
		dropdownTrigger:
			'[data-test-field-name="shiftIds"] .ember-basic-dropdown .ember-power-select-trigger',
		error: text('.form-field--errors'),
		value: collection('.ember-power-select-multiple-options li')
	},
	...CONDITIONS_CONTAINER,
	invalidPhoneBanner: {
		...PHONE_BANNER,
	},
	epPathAccordian: collection('.ep-path-accordion', ESCALATION_PATH),
	addEpLvlBtn: {
		scope: '[data-test-id="add-ep-level"] ',
	},
	repeatCount: {
		scope: '[data-test-field-name="repeatCount"]',
		input: {
			scope: 'input',
		},
		error: text('.form-field--errors'),
	},
	...STAKEHOLDER,
	invalidPhBanner: {
		scope: '[data-test-id="fs-alert-id"]',
	},
	invalidPhWarningModal: {
		scope: '.invalid-ph-warning-modal',
		proceesInvalidPhDialogBtn: {
			scope: '.invalid-ph-warning-modal-proceed-btn',
		},
		cancelBtn: {
			scope: '[data-test-id="modal-cancel"]',
		},
	},
	submit: {
		scope: '[data-test-id="ep-form-submit"]',
	},
	cancel: {
		scope: '[data-test-id="ep-form-cancel"]',
	},
	delete: {
		scope: '[data-test-id="ep-delete-button"]',
	},
	deleteModal: {
		scope: '.delete-policy-confirmation-modal',
		modalBody: {
			scope: '[data-test-id="ui-modal-body"]',
			deleteScope: collection('p'),
		},
		modalSubmit: {
			scope: '[data-test-id="modal-submit"]',
		},
	},
	closeConfirmationModal: {
		scope: '.close-policy-confirmation-modal',
		modalBody: {
			scope: '[data-test-id="ui-modal-body"]',
		},
		modalSubmit: {
			scope: '[data-test-id="modal-submit"]',
		},
		modalCancel: {
			scope: '[data-test-id="modal-cancel"]',
		},
	},
};

import {
	hasClass,
	text,
	collection,
	attribute,
} from 'ember-cli-page-object';
import TIMELINE from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/timeline/preview';

const phoneBanner = {
	scope: '.oncall-phone-notification-banner',
	msg: text('span'),
	link: {
		scope: '.update_contact_link',
	},
};

const section = {
	header: {
		scope: '.shift-display-title',
		name: attribute('aria-label'),
	},
	actions: {
		scope: '.btn-more-dots',
		dropdown: {
			scope: '.ember-basic-dropdown-trigger',
		},
		editBtn: {
			scope: '[data-test-id="btn-edit-shift"]',
		},
		cloneBtn: {
			scope: '[data-test-id="btn-clone-shift"]',
		},
		deleteBtn: {
			scope: '[data-test-id="btn-delete-shift"]',
		},
	},
	invalidPhoneBanner: {
		...phoneBanner,
	},
	...TIMELINE
};

export default {
	createShiftLink: {
		scope: "[data-test-id='ocs-create-shift-link']",
		disabled: hasClass('disabled'),
	},
	shiftSection: collection('.ocs-shift-section', section),
	emptyState: {
		scope: '.ocs-schedule-no-shifts',
		createShiftLink: {
			scope: '.btn-link',
		},
		msg: {
			scope: '.empty-message',
		},
	},
	deleteConfirmation: {
		scope: '.ember-modal-dialog',
		submit: {
			scope: '[data-test-id="modal-submit"]',
		},
		cancel: {
			scope: '[data-test-id="modal-cancel"]'
		}
	},
	epBanner: {
		scope: '.oncall-show-ep-banner',
	},
};

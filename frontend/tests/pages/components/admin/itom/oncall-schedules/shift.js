import { text, collection, property, attribute } from 'ember-cli-page-object';
import ROSTER_MEMBERS from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/shift/roster-details/add-roster-members';
import ROTATION_TYPE from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/shift/roster-details/rotation-type';
import TIMELINE from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/timeline/preview';
import SHIFT_REMINDERS_TAB from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/shift-reminders-tab';

const phoneBanner = {
	scope: '.oncall-phone-notification-banner',
	msg: text('span'),
	link: {
		scope: '.update_contact_link',
	},
};

const tabContents = {
	rosterLeftPane: {
		scope: '.roster-left-pane',
		header: text('h4'),
		rosterMembers: {
			...ROSTER_MEMBERS
		}
	},
	rosterRightPane: {
		scope: '.roster-right-pane',
		header: text('h4'),
		rotationType: {
			...ROTATION_TYPE
		},
		replicatePrimaryOncallBtn: {
			scope: '[data-test-id="replicate-roster-link"]'
		}
	}
}

export default {
	header: {
		scope: '.oncall-shift-header',
		title: text('.oncall-shift-title'),
		setupLink: {
			scope: '.setup-oncall-link'
		}
	},
	nameField: {
		scope: '[data-test-field-name="name"]',
		input: {
			scope: 'input'
		}
	},
	rosterTabContainer: {
		scope: '.roster-tab-container',
		tabItems: collection('.tabs__items a'),
		tabContentPane: collection('.tabs__content__pane', tabContents)
	},
	shiftTabContainer: {
		scope: '.shift-tab-container',
		tabItems: collection('.tabs__items a'),
		rosterDetailsTab: {
			scope: '[data-test-id="roster-details-tab"]'
		},
		shiftRemindersTab: {
			scope: '[data-test-id="shift-reminders-tab"]'
		}
	},
	shiftRemindersTabContent: {
		...SHIFT_REMINDERS_TAB
	},
	timezoneContainer: {
		scope: '.shift-date-timezone-container',
		startDate: {
			scope: '[data-test-field-name="startDate"]',
			disabled: property('disabled', '.date-text-field'),
		},
		endDateToggle: {
			scope: '.toggle-switch .ember-checkbox'
		},
		endDate: {
			scope: '[data-test-field-name="endDate"]',
		},
		timezone: {
			scope: '[data-test-field-name="timezone"]',
			disabled: attribute(
				'aria-disabled',
				'.ember-basic-dropdown-trigger'
			)
		}
	},
	shiftPreview: {
		...TIMELINE
	},
	footer: {
		scope: '.oncall-shift-footer',
		saveBtn: {
			scope: '.btn-primary'
		},
		cancelBtn: {
			scope: '.btn-secondary'
		}
	},
	popupModal: {
		scope: '.ocs-popup-modal-container',
		saveBtn: {
			scope: '.btn-primary'
		},
		fixIssueBtn: {
			scope: '[data-test-id="ocs-fix-ph-issues-btn"]'
		}
	},
	invalidPhoneBanner: {
		...phoneBanner,
	},
	deleteBtn: {
		scope: '[data-test-id="delete-shift-button"]'
	}
}
import { collection, triggerable } from 'ember-cli-page-object';
import ITEM from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/schedule-item'

export default {
	title: {
		scope: '.oncall-schedule-list-title h3',
	},
	addBtn: {
		scope: "[data-test-id='new-oncall-schedule-btn']",
	},
	table: {
		scope: '.oncall-schedule-table',
		scheduleItems: collection('.schedule-item', ITEM),
	},
	nextPageBtn: {
		scope: "[data-test-id='next-btn']",
	},
	emptyState: {
		scope: '.no-schedule-container',
		createScheduleLink: {
			scope: '.btn-link',
		},
		msg: {
			scope: '.empty-message'
		}
	},
	searchSchedule: {
		scope: '[data-test-id="oncall-schedule-list-search-field"]'
	},
	triggerKeyUpOnSearchField: triggerable('keyup', '[data-test-id="oncall-schedule-list-search-field"]'),
	sidebar: collection('.help-text'),
	createScheduleModal: {
		scope: '.create-schedule-confirmation-modal',
	},
	pageSize: {
		scope: '[data-test-id="update-per-page"]',
		dropdown: {
			scope: '.ember-basic-dropdown .ember-basic-dropdown-trigger',
		},
		menuItems: collection('.ember-basic-dropdown .ember-basic-dropdown-content .basic-dropdown-item'),
	},
};

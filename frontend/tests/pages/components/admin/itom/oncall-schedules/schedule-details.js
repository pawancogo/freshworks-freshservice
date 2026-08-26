import { text, hasClass } from 'ember-cli-page-object';
import ShiftList from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/shift-list';
import ScheduleForm from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/schedule-form';

export default {
	shiftList: {
		...ShiftList,
	},
	scheduleForm: {
		...ScheduleForm,
	},
	header: {
		scope: '.oncall-schedule-header',
		name: text('.oncall-schedule-header-left-pane h2'),
		group: text('.oncall-schedule-header-left-pane .semi-bold'),
		calendarLink: {
			scope: '.oncall-schedule-header-right-pane .calendar-link',
		},
		actions: {
			scope: '[data-test-id="schedule-drop-down-btn-more-dots"]',
			dropdown: {
				scope: '.ember-basic-dropdown-trigger',
			},
			editBtn: {
				scope: '[data-test-id="btn-edit-schedule"]',
			},
			deleteBtn: {
				scope: '[data-test-id="btn-delete-schedule"]',
			},
		},
	},
	description: text('.schedule-description'),
	incidentAlert: text('.alert-content'),
	tabs: {
		scope: '[data-test-id="ocs-schedule-tabs"]',
		shift: {
			scope: '[data-test-id="shifts-list-tab"]',
		},
		isShiftTabActive: hasClass('active', '[data-test-id="shifts-list-tab"]'),
		isEpTabActive: hasClass('active', '[data-test-id="escalation-policies-tab"]'),
		escalationPolicy: {
			scope: '[data-test-id="escalation-policies-tab"]',
		},
	},
	deleteScheduleText1: text('[data-test-id="text-1"]'),
	deleteScheduleText2: text('[data-test-id="text-2"]'),
	deleteScheduleText3: text('[data-test-id="text-3"]')
};

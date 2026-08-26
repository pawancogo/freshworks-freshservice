import { text, clickable, property, hasClass } from 'ember-cli-page-object';
import TIME_INTERVAL_SELECT from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/shift/shift-reminders-tab/time-interval-select';

export default {
	title: text('h3.oncall-shift-title'),
	description: text('p.description'),
	alertBanner: {
		scope: '.oncall-show-email-notification-banner',
		isVisible: property('isVisible'),
		message: text('.notification-text'),
		link: {
			scope: 'a'
		}
	},
	reminderContainer: {
		scope: '.shift-reminder-container',
		isVisible: property('isVisible'),
		
		headers: {
			reminderTime: text('.shift-reminder-header .shift-reminder-col:first-child'),
			overrideSetting: text('.shift-reminder-header .shift-reminder-col:last-child'),
			tooltip: {
				scope: '[data-tippy-root]',
				icon: {
					scope: '.ember-svg'
				}
			}
		},
		timeInterval: {
			scope: '.reminder-time-col',
			...TIME_INTERVAL_SELECT,
			hoursLabel: text('span'),
			isDisabled: hasClass('disabled', 'span')
		},
		overrideCheckbox: {
			scope: '#override-agent-preference-for-shift-reminder',
			isChecked: property('checked'),
			isDisabled: property('disabled'),
			click: clickable()
		}
	}
};

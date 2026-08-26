import { text, attribute } from 'ember-cli-page-object';

export default {
	name: text('.schedule-item-info'),
	invalidPhoneNumberIcon: {
		scope: '.schedule-item-invalid-notification'
	},
	groupName: text('.schedule-group .group-name'),
	calendarLink: {
		scope: '.calendar-link',
	},
	calendarLinkAttr: attribute('href', '.calendar-link')
};
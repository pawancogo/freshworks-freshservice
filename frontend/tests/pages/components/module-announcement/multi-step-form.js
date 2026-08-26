import { create, clickable } from 'ember-cli-page-object';

export default create({
	goToScheduleTab: clickable('[data-test-id="announcement-schedule-tab"]'),
	goBack: clickable('[data-test-id="announcement-form-back-button"]')
});

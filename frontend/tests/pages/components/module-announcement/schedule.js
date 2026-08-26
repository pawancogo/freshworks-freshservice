import { create, clickable } from 'ember-cli-page-object';

export default create({
	proceedToAudienceTab: clickable('[data-test-id="proceed-schedule-tab-button"]')
});

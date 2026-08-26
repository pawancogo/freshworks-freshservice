import { create, text } from 'ember-cli-page-object';

// Selectors
const SELECTORS = {
	TAB_TITLE: '.service-mapping-text',
	DEFAULT_STATE_BUTTON: '.default-content .ams-title',
	INTEGRATION_NAME: '.integration-list-item .content .name'

};

export default create({
	tabTitle: text(SELECTORS.TAB_TITLE),
	emptyText: text(SELECTORS.DEFAULT_STATE_BUTTON),
	integrationLinkName: text(SELECTORS.INTEGRATION_NAME)
});

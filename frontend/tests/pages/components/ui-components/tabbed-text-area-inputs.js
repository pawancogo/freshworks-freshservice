import { create, collection, value } from 'ember-cli-page-object';

const SELECTORS = {
	TAB_ITEM: '[role="tab"]',
	TAB_CONTENT: '[role="tabpanel"]',
	TAB_PANEL_INPUT_CONTENT: '[role="tabpanel"] textarea',
};
export default create({
	tabsList: collection(SELECTORS.TAB_ITEM),
	tabsContentList: collection(SELECTORS.TAB_PANEL_INPUT_CONTENT, {
		tabContent: value(),
	}),
});

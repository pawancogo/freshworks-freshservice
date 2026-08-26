import {
	create,
	count,
	clickable,
	text
} from 'ember-cli-page-object';

const collabTabs = '.tabs__items .tabs__item';
const iconOnlyIabs = '.tab-icon-only .tabs__item';
const collabActiveTabText = '.tabs__item.active .tab-title';
const accordionHeader = "[data-test-id='ui-accordion-trigger']";
const headerAppIcons = '.app-list .app-icon';
const slackTab = '[data-test-id="slack-tab"]';
const msTeamsTab = '[data-test-id="ms_teams-tab"]'

export default create({
	collabTabsCount: count(collabTabs),
	clickAccordionHeader: clickable(accordionHeader),
	activeTab: text(collabActiveTabText),
	headerAppIconsCount: count(headerAppIcons),
	iconOnlyTabsCount: count(iconOnlyIabs),
	clickSlackTab: clickable(slackTab),
	clickTeamsTab: clickable(msTeamsTab),
});

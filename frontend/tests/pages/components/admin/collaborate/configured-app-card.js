import {
	create,
	property,
	clickable,
	attribute,
	isVisible,
	text
} from 'ember-cli-page-object';

let appToggleBtn = "[data-test-id='collab-app-toggle'] input";
let channelToggleBtn = "[data-test-id='collab-channel-toggle'] input";
const viewConfig = '.view-config-wrapper';
const msTeamsConfigLink = '[data-test-id="ms_teams_config"] .bottom-configure-section .view-config-wrapper '
const msTeamsToggleBtn = '[data-test-id="ms_teams_config"] [data-test-id="collab-app-toggle"]'
const slackToggleBtn = '[data-test-id="slack_config"] [data-test-id="collab-app-toggle"]'
const channelToggle = '[data-test-id="collab-channel-toggle"]'
const msTeamsAuthorizeLink = '.upgrade-info .alert-content'
const uninstallBtn = '[data-test-id="zoom_config"] .bottom-configure-section .btn'
const uninstallPopUp = '.unstall-app-confirmation-message-box'

export default create({
	clickAppToggleBtn: clickable(appToggleBtn),
	clickChannelToggleBtn: clickable(channelToggleBtn),
	isAppEnabled: property('checked', appToggleBtn),
	isChannelEnabled: property('checked', channelToggleBtn),
	viewConfigLink: attribute('href', viewConfig),
	msTeamsConfigLink: attribute('href', msTeamsConfigLink),
	isMsTeamsToggleVisible: isVisible(msTeamsToggleBtn),
	isSlackToggleVisible: isVisible(slackToggleBtn),
	isChannelToggleVisible: isVisible(channelToggle),
	msTeamsAuthorizeLink: text(msTeamsAuthorizeLink),
	zoomUninstallBtn: clickable(uninstallBtn),
	uninstallPopUpBox: isVisible(uninstallPopUp),
	reAuthorizeLink: {
		scope: '[data-test-id="re-authorise-link"]',
	},
});

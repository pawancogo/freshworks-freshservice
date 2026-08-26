import { create, isVisible, attribute } from 'ember-cli-page-object';

const defaultCollabSection = '.collaborate-section';
const configuredCollabSection = '.collaborate-section.configured';
const msTeamsInstallLinkBtn = '[data-test-id="ms_teams_card"] .buttons-container .btn.configure-btn'
const slackInstallLinkBtn = '[data-test-id="slack_card"] .buttons-container .btn.configure-btn'

export default create({
	isDefaultCollabSectionVisible: isVisible(defaultCollabSection),
	isConfiguredCollabSectionVisible: isVisible(configuredCollabSection),
	msTeamsInstallLink: attribute('href', msTeamsInstallLinkBtn),
	slackInstallLink: attribute('href', slackInstallLinkBtn)
});

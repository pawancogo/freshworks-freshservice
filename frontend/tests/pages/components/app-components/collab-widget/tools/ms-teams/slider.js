import {
	create,
	isVisible,
	clickable,
	collection,
	text
} from 'ember-cli-page-object';

const loader = '[data-test-id="collab-slider-loader"]';
const authError = '[data-test-id="authorisation-error"]';
const cancelAuth = '[data-test-btn="cancel"]'
const teamSelector = '[formserv-field-name="team"]';
const channelSelector = '[formserv-field-name="channel"]';
const submitButton = '.submit-button button';
const visiblePanelHeader = '.collapsible-panel.open .panel-header';
const hiddenPanelHeader = '.collapsible-panel:not(.open) .panel-header';
const existingChannelForm = '[data-test-id="existing-channel-collab"]';
const newChannelForm = '[data-test-id="new-channel-collab"]';
const panelHeader = '.collapsible-panel .panel-header';
const newMeetingPanelHeader = '.collapsible-panel:last-child .panel-header'



export default create({
	loaderSelector:loader,
	loader: isVisible(loader),
	authError: isVisible(authError),
	cancelAuthClick: clickable(cancelAuth),
	teamSelector,
	channelSelector,
	submitButtonClick: clickable(submitButton),
	existingChannelFormHeaderClick: clickable(visiblePanelHeader),
	newChannelFormHeaderClick: clickable(hiddenPanelHeader),
	exstingChannelForm: isVisible(existingChannelForm),
	newChannelForm: isVisible(newChannelForm),
	panelHeaderList: collection(panelHeader, {
		header: text('.panel-heading', {at: 0}),
		subheading: text('.panel-sub-heading', {at: 0})
	}),
	newMeetingPanelHeader: clickable(newMeetingPanelHeader)
})

import {
	create,
	isVisible,
	clickable,
	fillable,
	count,
	text,
	collection
} from 'ember-cli-page-object';

const newChannelAccordion = '.collapsible-panel:not(.open) .panel-header';
const channelInput = '[formserv-field-name="realm_channel_name"] input';
const slackUserSelector =  '[data-test-id="slack-user-dropdown"] .ember-basic-dropdown';
const agentGroupSelector =  '[data-test-id="agent-group-dropdown"] .ember-basic-dropdown';
const submitButton = '.submit-button button';
const failedEmailToaster = '.slack-collab-flash-toaster-msg.active';
const viewEmailsBtn = '.slack-collab-flash-toaster-msg.active .view-emails-btn';
const failedEmailSlider =  '.new-channel-failed-user-slider';
const slackOptions = '[data-test-id="slack-user-dropdown"] .ember-power-select-options .ember-power-select-option';
const selectedUserBadge = '.selected-user-container .user-badge';
const selectedUserCloseBtn = '.selected-user-container .user-badge .close-btn';
const channelError = '[formserv-field-name="realm_channel_name"] .form-field--errors';
const failedUserEmail = '[data-test-id="failed-user-email"]';

export default create({
	clickNewChannelAccordion: clickable(newChannelAccordion),
	channelNameFill: fillable(channelInput),
	slackUserSelector,
	agentGroupSelector,
	submitButtonClick: clickable(submitButton),
	isFailedEmailToasterVisible: isVisible(failedEmailToaster),
	clickViewFailedEmails: clickable(viewEmailsBtn),
	isFailedEmailSliderVisible: isVisible(failedEmailSlider),
	slackOptionsCount: count(slackOptions),
	selectedUserCount: count(selectedUserBadge),
	removeSelectedUser: clickable(selectedUserCloseBtn, { at: 0 }),
	channelErrorText: text(channelError),
	failedUserEmails: collection(failedUserEmail)
})

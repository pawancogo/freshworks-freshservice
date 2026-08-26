import {
	create,
	isVisible,
	clickable,
	text,
	attribute,
	fillable
} from 'ember-cli-page-object';

const teamSelector = '[formserv-field-name="team"]';
const teamSelected = '[formserv-field-name="team"] .ember-power-select-selected-item';
const teamError = '[formserv-field-name="team"] .form-field--errors';
const channelSelector = '[formserv-field-name="realm_channel_name"]';
const channelInput = '[formserv-field-name="realm_channel_name"] input';
const channelError = '[formserv-field-name="realm_channel_name"] .form-field--errors';
const submitButton = '.submit-button button'

export default create({
	teamSelector,
	teamSelectedText: text(teamSelected),
	teamError: isVisible(teamError),
	channelSelector,
	channelNameFill: fillable(channelInput),
	channelError: isVisible(channelError),
	channelErrorText: text(channelError),
	channelInputDisabled: attribute('disabled', channelInput),
	submitButtonClick: clickable(submitButton)
})
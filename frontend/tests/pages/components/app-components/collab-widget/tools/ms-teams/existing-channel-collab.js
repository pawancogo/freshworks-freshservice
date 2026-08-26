import {
	create,
	isVisible,
	clickable,
	text,
	attribute
} from 'ember-cli-page-object';

const teamSelector = '[formserv-field-name="team"]';
const teamSelected = '[formserv-field-name="team"] .ember-power-select-selected-item';
const teamError = '[formserv-field-name="team"] .form-field--errors';
const channelSelector = '[formserv-field-name="channel"]';
const channelSelectTrigger = '[formserv-field-name="channel"] .ember-power-select-trigger';
const channelError = '[formserv-field-name="channel"] .form-field--errors';
const submitButton = '.submit-button button'

export default create({
	teamSelector,
	teamSelectedText: text(teamSelected),
	teamError: isVisible(teamError),
	channelSelector,
	channelError: isVisible(channelError),
	channelSelectorDisabled: attribute('aria-disabled', channelSelectTrigger),
	submitButtonClick: clickable(submitButton)
})
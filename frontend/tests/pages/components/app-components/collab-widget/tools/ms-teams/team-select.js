import {
	isVisible,
	clickable,
	text,
	create
} from 'ember-cli-page-object';


const teamSelector = '[data-test-field-name="team"]';
const teamSelectTrigger = '[data-test-field-name="team"] .ember-power-select-trigger'
const selectedTeam = '[data-test-field-name="team"] .ember-power-select-selected-item';
const teamDropdownLoader = '.ember-power-select-option--loading-message'
const servicebotError = '[data-test-id="servicebot-error"]'

export default create({
	teamSelector,
	selectedTeamText: text(selectedTeam),
	teamSelectTriggerClick: clickable(teamSelectTrigger),
	teamSelectLoader: isVisible(teamDropdownLoader),
	servicebotError: isVisible(servicebotError)
});
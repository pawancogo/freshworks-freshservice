import {
	create,
	clickable,
	isVisible,
	text
} from 'ember-cli-page-object';

let ptAccordion = '[data-test-id=pt-collapsible]';
let createStoryButton = '[data-test-id=btn-pt-integration]';
let ptSubmitButton = '[data-test-id=pt-create-submit-btn]';
let ptShowItem = '[data-test-id=pt-show-integration]';
let ptStoryItemStatus = '[data-test-id=pt-story-status]';
let emptyStory = '[data-test-id=pt-no-stories-linked]';
const selectDropdownButton = btnName => `[data-test-field-name=${btnName}] .ember-basic-dropdown`;
const getDropdownButton = btnName => `[data-test-field-name="${btnName}"]`;

export default create({
	accordionIsVisible: isVisible(ptAccordion),
	accordion: clickable(ptAccordion),
	createStoryButtonIsVisible: isVisible(createStoryButton),
	submitButtonIsVisible: isVisible(ptSubmitButton),
	clickSubmitButton: clickable(ptSubmitButton),
	clickCreateStory: clickable(createStoryButton),
	ptItems: isVisible(ptShowItem),
	ptStoryStatus: isVisible(ptStoryItemStatus),
	emptyStory: isVisible(emptyStory),
	projectDropdownClick: clickable(getDropdownButton("project")),
	storyTypeDropdownClick: clickable(getDropdownButton("storyType")),
	projectClickDropdown: selectDropdownButton("project"),
	storyTypeClickDropdown: selectDropdownButton("storyType"),
	dropDownText: text('.ember-power-select-options > li:nth-child(1)')
});

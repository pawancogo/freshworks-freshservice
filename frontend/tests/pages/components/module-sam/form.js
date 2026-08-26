import {
	clickable,
	fillable,
	create,
	text,
	isVisible,
	triggerable,
	attribute,
	value
} from 'ember-cli-page-object';

import { find } from '@ember/test-helpers';

import formFields from 'freshservice/tests/pages/components/utils/form-fields';

// form actions
let addSamTrigger = '[data-test-id=add-software]';
let editSamTrigger = '[data-test-id=edit-software]';
let formSubmit = '[data-test-id=sam-create-edit-submit]';
let formClose = '[data-test-id=ember-modal-close]';
let samForm = '.sam-form-container';

// fields
let addDescription = '[data-test-id=add-description]';
let name = '[data-test-field-name=name] input';
let nameWrap = '[data-test-field-name=name]';
let nameOptn = `${nameWrap} .ember-power-select-option:first-child`;
let nameSelect = '[data-test-id=software-name-value]';
let description = '[data-test-field-name=description] textarea';
let notes = '[data-test-field-name=notes] textarea';

export default create({

	// dom exists - fields
	exists: isVisible(samForm),
	descriptionExists: isVisible(description),
	addSamExists: isVisible(addSamTrigger),

	// set value
	fillName: fillable(name),
	fillDescription: fillable(description),
	fillNotes: fillable(notes),
	fillSoftwareSearch: fillable(`${nameWrap} .ember-power-select-search-input`),

	// trigger events
	mouseOverOption: triggerable('mouseover', nameOptn),

	// attribute checks
	isOptionHighlighted: attribute('data-current', nameOptn),

	// get value
	nameValue: value(name),
	descriptionValue: value(description),
	notesValue: value(notes),

	// text
	addSamTriggerText: text(addSamTrigger),
	editSamTriggerText: text(editSamTrigger),
	formSubmitText: text(formSubmit),

	// clicks
	submitForm: clickable(formSubmit),
	triggerAdd: clickable(addSamTrigger),
	triggerEdit: clickable(editSamTrigger),
	closeModal: clickable(formClose),
	addDescription: clickable(addDescription),
	openSoftwareSelect: clickable(`${nameWrap} .ember-basic-dropdown-trigger`),

	// form fields
	formUtils: formFields,

	// async functions
	async getName() {
		let field = find(nameWrap);
		return field.querySelector(nameSelect).innerText;
	}
});

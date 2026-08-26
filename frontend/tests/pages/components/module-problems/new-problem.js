import { create, isVisible, collection, text, clickable, fillable } from 'ember-cli-page-object';
import { getter } from 'ember-cli-page-object/macros';

export default create({
  //Default fields
	hasRequestor: isVisible('[data-test-field-name="requesterId"]'),
	hasAddNewRequesterLink: isVisible('[data-test-field-name="requesterId"] .add-new-requester-btn'),
	hasSubject: isVisible('[data-test-field-name="subject"]'),
	subjectText: text('[data-test-field-name="subject"] input'),
  hasDescription: isVisible('[data-test-field-name="description"]'),
	hasStatus: isVisible('[data-test-field-name="status"]'),
	hasImpact: isVisible('[data-test-field-name="impact"]'),
	hasPriority: isVisible('[data-test-field-name="priority"]'),
	hasDueBy: isVisible('[data-test-field-name="dueBy"]'),
	hasGroup: isVisible('[data-test-field-name="groupId"]'),
	hasAssignedTo: isVisible('[data-test-field-name="responderId"]'),
	hasDepartment: isVisible('[data-test-field-name="departmentId"]'),
	departmentText: text('[data-test-field-name="departmentId"] .ember-power-select-selected-item'),
	isDepartmentSelected: isVisible('[data-test-field-name="departmentId"] .ember-power-select-selected-item'),
	hasCategory: isVisible('[data-test-field-name="category"]'),

  //Custom fields
	hasCustomTextField: isVisible('[data-test-field-name="customFields.custom_text"]'),
	hasCustomParaField: isVisible('[data-test-field-name="customFields.custom_paragraph"]'),
	hasCustomCheckboxField: isVisible('[data-test-field-name="customFields.custom_checkbox"]'),
	hasCustomNumberField: isVisible('[data-test-field-name="customFields.custom_number"]'),
	hasCustomDecimalField: isVisible('[data-test-field-name="customFields.custom_decimal"]'),
	hasCustomDateTimeField: isVisible('[data-test-field-name="customFields.custom_date"]'),
	hasCustomNestedField: isVisible('[data-test-field-name="customFields.nested_field"]'),
	hasCustomDropdownField: isVisible('[data-test-field-name="customFields.custom_dropdown"]'),

  //Additional fields
	hasAttachFiles: isVisible('[data-test-id="problem-new-form-attach-files"]'),
	hasAssociateAsset: isVisible('[data-test-id="ticket-new-form-associate-asset"]'),
	hasBreadCrumbs: isVisible('#header-page-title-container'),
	hasNewProblemForm: isVisible('.new-problem-form-container'),
	hasCustomTextError: isVisible('[data-test-field-name="customFields.custom_text"] .form-field--errors'),

	//Requester fields
	requesterInputText: text('[data-test-field-name="requesterId"] .ember-power-select-selected-item'),

	//Form field buttons
	cancelBtn: clickable('[data-test-id="new-problem-cancel"]'),
	saveBtn: clickable('[data-test-id="new-problem-form-submit"]'),

	//fillable fields
	fillSubject: fillable('[data-test-field-name="subject"] input'),
	fillDescription: fillable('.froala-editor-container .fr-element'),
	fillCustomTextField: fillable('[data-test-field-name="customFields.custom_text"] input'),
	fillCustomParaField: fillable('[data-test-field-name="customFields.custom_paragraph"] textarea'),
	toggleCustomCheckboxField: clickable('[data-test-field-name="customFields.custom_checkbox"] input'),

	allFormFieldLabels: collection('.form-field[data-test-field-name] .form-field--label'),

	visibleRequiredFieldLabels: getter(function () {
		return this.allFormFieldLabels
			.filter((el) => el.isVisible)
			.map((el) => el.text)
			.filter((text) => text.includes('*'))
	}),

	allTypesOfFields: getter(function () {
		const defaultFields = [this.hasRequestor, this.hasAddNewRequesterLink, this.hasSubject, this.hasDescription, this.hasStatus,
			this.hasImpact, this.hasPriority, this.hasDueBy, this.hasGroup, this.hasAssignedTo, this.hasDepartment,  this.hasCategory];

		const customFields = [this.hasCustomTextField, this.hasCustomParaField, this.hasCustomCheckboxField, this.hasCustomNumberField,
			this.hasCustomDecimalField, this.hasCustomDateTimeField, this.hasCustomNestedField, this.hasCustomDropdownField];

		const additionalFields = [this.hasAssociateAsset, this.hasAttachFiles];

		return {
			default: defaultFields,
			custom: customFields,
			additional: additionalFields
		};
	})
});

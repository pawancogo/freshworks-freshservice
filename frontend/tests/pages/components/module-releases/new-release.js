import { create, isVisible, text, clickable, fillable } from 'ember-cli-page-object';
import { getter } from 'ember-cli-page-object/macros';

export default create({
	//Default fields
	hasSubject: isVisible('[data-test-field-name="subject"]'),
	subjectText: text('[data-test-field-name="subject"] input'),
	hasDescription: isVisible('[data-test-field-name="description"]'),
	hasStatus: isVisible('[data-test-field-name="status"]'),
	hasPriority: isVisible('[data-test-field-name="priority"]'),
	hasGroup: isVisible('[data-test-field-name="groupId"]'),
	hasAssignedTo: isVisible('[data-test-field-name="responderId"]'),
	hasDepartment: isVisible('[data-test-field-name="departmentId"]'),
	departmentText: text('[data-test-field-name="departmentId"] .ember-power-select-selected-item'),
	isDepartmentSelected: isVisible('[data-test-field-name="departmentId"] .ember-power-select-selected-item'),
	hasCategory: isVisible('[data-test-field-name="category"]'),
	hasReleaseType: isVisible('[data-test-field-name="releaseType"]'),

	//Custom fields
	hasCustomTextField: isVisible('[data-test-field-name="customFields.custom_text"]'),
	hasCustomParaField: isVisible('[data-test-field-name="customFields.custom_paragraph"]'),
	hasCustomCheckboxField: isVisible('[data-test-field-name="customFields.custom_checkbox"]'),
	hasCustomNumberField: isVisible('[data-test-field-name="customFields.custom_number"]'),
	hasCustomDecimalField: isVisible('[data-test-field-name="customFields.custom_decimal"]'),
	hasCustomNestedField: isVisible('[data-test-field-name="customFields.nested_field"]'),
	hasCustomDropdownField: isVisible('[data-test-field-name="customFields.custom_dropdown"]'),

	//Additional fields
	hasAttachFiles: isVisible('[data-test-id="release-new-form-attach-files"]'),
	hasAssociateAsset: isVisible('[data-test-id="ticket-new-form-associate-asset"]'),
	hasBreadCrumbs: isVisible('#header-page-title-container'),
	hasNewReleaseForm: isVisible('.new-release-form-container'),
	hasCustomTextError: isVisible('[data-test-field-name="customFields.custom_text"] .form-field--errors'),

	//Form field buttons
	cancelBtn: clickable('[data-test-id="new-release-cancel"]'),
	saveBtn: clickable('[data-test-id="new-release-form-submit"]'),

	//fillable fields
	fillSubject: fillable('[data-test-field-name="subject"] input'),
	fillDescription: fillable('.froala-editor-container .fr-element'),
	fillCustomTextField: fillable('[data-test-field-name="customFields.custom_text"] input'),
	fillCustomParaField: fillable('[data-test-field-name="customFields.custom_paragraph"] textarea'),
	toggleCustomCheckboxField: clickable('[data-test-field-name="customFields.custom_checkbox"] input'),

	allTypesOfFields: getter(function () {
		const defaultFields = [
			this.hasSubject, this.hasDescription, this.hasStatus, this.hasPriority,
			this.hasGroup, this.hasAssignedTo, this.hasDepartment, this.hasCategory,
			this.hasReleaseType
		];
		const customFields = [
			this.hasCustomTextField, this.hasCustomParaField, this.hasCustomCheckboxField,
			this.hasCustomNumberField, this.hasCustomDecimalField, this.hasCustomNestedField,
			this.hasCustomDropdownField
		];
		const additionalFields = [ this.hasAssociateAsset, this.hasAttachFiles ];

		return {
			default: defaultFields,
			custom: customFields,
			additional: additionalFields
		};
	})
});

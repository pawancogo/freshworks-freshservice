import { create, isVisible, collection, clickable, text, attribute, fillable, triggerable, value } from 'ember-cli-page-object';

const defaultFieldPrefix = 'data.formData.';
const customFieldPrefix = `${defaultFieldPrefix}customFields.`;

const getFieldSelector = (fieldName, customField = true) => {
  return `[data-test-field-name="${customField ? customFieldPrefix : defaultFieldPrefix}${fieldName}"]`;
};

const getFieldInputSelector = (fieldName, customField = true, inputType = 'input') => {
  return `${getFieldSelector(fieldName, customField)} ${inputType}`;
};

const formHeading = '[data-test-id="form-heading"]';
const updateFormBtn = '[data-test-id="task-form-submit-btn"]';
const sectionField = '[data-test-field-name="cf_section_new_hire_details"]';
const textField = getFieldSelector('cf_single_line_text');
const textFieldInput = getFieldInputSelector('cf_single_line_text');
const secondColTextFieldInput = getFieldInputSelector('cf_text_second_col');
const paragraphField = getFieldSelector('cf_paragraph');
const checkboxField = getFieldSelector('cf_checkbox');
const numberField = getFieldSelector('cf_number');
const numberFieldInput = getFieldInputSelector('cf_number');
const decimalField = getFieldSelector('cf_decimal');
const decimalFieldInput = getFieldInputSelector('cf_decimal');
const dropdownField = getFieldSelector('cf_dropdown_with_custom_choices');
const dropdownFieldClearBtn = `${getFieldSelector('cf_dropdown_with_custom_choices')} .ember-power-select-clear-btn`;
const dateField = getFieldSelector('cf_date_with_time');
const dependentField = getFieldSelector('cf_level_1');
const urlField = getFieldSelector('cf_url');
const urlFieldInput = getFieldInputSelector('cf_url');
const attachmentField = getFieldSelector('cf_attachment');
const attachmentFieldInput = getFieldInputSelector('cf_attachment');
const attachments = '.uploaded-file-list .list-file-item';
const deleteAttachmentBtn = 'button.delete-file';
const dynamicSectionField = getFieldSelector('cf_dd_with_dynamic_section');
const nestedDynamicCheckboxField = getFieldSelector('dynamic_checkbox');
const nestedDynamicTextField = getFieldSelector('cf_dynamic_text');
const emailField = getFieldSelector('cf_email');
const emailFieldInput = getFieldInputSelector('cf_email');
const locationLookupField = getFieldSelector('data_source_dropdown_location');
const customObjectLookupField = getFieldSelector('data_source_custom_obj');
const errorFields = '.form-field--has-errors';
const errorMsg = '.form-field--errors';

export default create({
  formHeading: text(formHeading),
  isFormHeadingVisible: isVisible(formHeading),
  isUpdateFormBtnVisible: isVisible(updateFormBtn),
  isUpdateFormBtnDisabled: attribute('disabled', updateFormBtn),
  isSectionFieldVisible: isVisible(sectionField),
  isTextFieldVisible: isVisible(textField),
  textFieldValue: value(textFieldInput),
  isParagraphFieldVisible: isVisible(paragraphField),
  isCheckboxFieldVisible: isVisible(checkboxField),
  isNumberFieldVisible: isVisible(numberField),
  isDecimalFieldVisible: isVisible(decimalField),
  isDropdownFieldVisible: isVisible(dropdownField),
  isDateFieldVisible: isVisible(dateField),
  isDependentFieldVisible: isVisible(dependentField),
  isUrlFieldVisible: isVisible(urlField),
  isAttachmentFieldVisible: isVisible(attachmentField),
  isDynamicSectionFieldVisible: isVisible(dynamicSectionField),
  isNestedDynamicCheckboxFieldVisible: isVisible(nestedDynamicCheckboxField),
  isNestedDynamicTextFieldVisible: isVisible(nestedDynamicTextField),
  isEmailFieldVisible: isVisible(emailField),
  isLocationLookupFieldVisible: isVisible(locationLookupField),
  isCustomObjectLookupFieldVisible: isVisible(customObjectLookupField),
  clickUpdateBtn: clickable(updateFormBtn),
  errorFields: collection(errorFields, {
    errorFieldName: attribute('data-test-field-name'),
    errorMessage: text(errorMsg),
  }),
  fillTextField: fillable(textFieldInput),
  fillSecondColTextField: fillable(secondColTextFieldInput),
  fillNumberField: fillable(numberFieldInput),
  fillUrlField: fillable(urlFieldInput),
  fillDecimalField: fillable(decimalFieldInput),
  fillEmailField: fillable(emailFieldInput),
  clearDropdownField: clickable(dropdownFieldClearBtn),
  addAttachment: triggerable('change', attachmentFieldInput),
  attachments: collection(attachments, {
    deleteAttachment: clickable(deleteAttachmentBtn),
  }),
});

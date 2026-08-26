import { attribute, clickable, fillable, create, isVisible, collection, value } from 'ember-cli-page-object';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { find } from '@ember/test-helpers';

export default create({
    newForm: {
        exists: isVisible('[data-test-task-modal-form]'),
        hasSubmitBtn: isVisible('[data-test-task-modal-form-submit]'),
        hasErrorName: isVisible('[data-test-field-name="title"] .form-field--errors'),
        hasFieldWorkspace: isVisible('[data-test-field-name="workspaceId"] .ember-power-select-trigger'),
        workspaceField: {
            scope: '[data-test-field-name="workspaceId"] .ember-power-select-trigger',
            isDisabled: attribute('aria-disabled'),
        },
        hasFieldTitle: isVisible('[data-test-field-name="title"] input'),
		hasFieldDescription: isVisible('[data-test-field-name="description"] .froala-editor-container [contenteditable="true"]'),
		descriptionField: {
			isRequired: isVisible('[data-test-field-name="description"] .star'),
			hasError: isVisible('[data-test-field-name="description"] .form-field--errors'),
		},
		hasFieldGroupId: isVisible('[data-test-field-name="groupId"] .ember-power-select-trigger'),
		groupIdField: {
			isRequired: isVisible('[data-test-field-name="groupId"] .star'),
			hasError: isVisible('[data-test-field-name="groupId"] .form-field--errors'),
			isDisabled: attribute('aria-disabled', '[data-test-field-name="groupId"] .ember-power-select-trigger'),
		},
		hasFieldOwnerId: isVisible('[data-test-field-name="ownerId"] .ember-power-select-trigger'),
		ownerIdField: {
			isRequired: isVisible('[data-test-field-name="ownerId"] .star'),
			hasError: isVisible('[data-test-field-name="ownerId"] .form-field--errors'),
			isDisabled: attribute('aria-disabled', '[data-test-field-name="ownerId"] .ember-power-select-trigger'),
		},
		hasFieldStatus: isVisible('[data-test-field-name="task-new-or-edit-form"] [data-test-field-name="status"] .ember-power-select-trigger'),
		hasFieldNotifyBefore: isVisible('[data-test-field-name="notifyBefore"] .ember-power-select-trigger'),
		notifyBeforeField: {
			scope: '[data-test-field-name="notifyBefore"] .ember-power-select-trigger',
			isDisabled: attribute('aria-disabled'),
		},
		hasFieldDueDate: isVisible('[data-test-field-name="dueDate"]'),
		hasFieldCustomDropdown: isVisible('[data-test-field-name="customField.cf_custom_dropdown"]'),
		hasFieldCustomCheckbox: isVisible('[data-test-field-name="customField.cf_custom_checkbox"]'),
		customDropdownField: {
			isDisabled: attribute('aria-disabled', '[data-test-field-name="customField.cf_custom_dropdown"] .ember-power-select-trigger'),
		},
		customTextField: {
			isRequired: isVisible('[data-test-field-name="customField.cf_custom_text"] .star'),
			hasError: isVisible('[data-test-field-name="customField.cf_custom_text"] .form-field--errors'),
		},
        hasErrorTitle: isVisible('[data-test-field-name="title"] .form-field--errors'),
        hasGoogleCalenderVisible: isVisible('[data-test-id="gc_checkbox"]'),
        fillTitle: fillable('[data-test-field-name="title"] input'),
		fillDescription: fillable('[data-test-field-name="description"] .froala-editor-container [contenteditable="true"]'),
        fillNote: fillable('.froala-editor-container .fr-element'),
        getTitle: value('[data-test-field-name="title"] input'),
		getDescription: value('[data-test-field-name="description"] .froala-editor-container [contenteditable="true"]'),
		getWsFieldSelector: '[data-test-field-name="workspaceId"]',
		workspaceDropdownTrigger: clickable('[data-test-field-name="workspaceId"] .ember-basic-dropdown-trigger'),
		workspaceDropdownOptions: collection('[data-test-field-name="workspaceId"] .ember-power-select-option .ws-name'),
        save: clickable('[data-test-task-modal-form-submit]'),
        cancel: clickable('[data-test-id="modal-cancel"]'),
        selectStatusDropdown: clickable('[data-test-id="task-status-menu"] .ember-basic-dropdown-trigger'),
        fillSearchInput: fillable('[data-test-id="task-status-menu"] .status-search-input'),
        statusChoiceVisible: isVisible('[data-test-id="task-status-menu"] .task-option-item'),
        selectStatus: async (statusIndex) => await FormFields.selectSingle('status', statusIndex, '[data-test-task-modal-form]'),
        selectStatusOpen: clickable('[data-test-field-name="status"] [data-option-index="0"]'),
        selectStatusInProgress: clickable('[data-test-field-name="status"] [data-option-index="1"]'),
        selectStatusCompleted: clickable('[data-test-field-name="status"] [data-option-index="2"]'),
        checkIfStatusOptionExists: async (optionText) => await FormFields.checkIfOptionExists('status', optionText, null, '[data-test-task-modal-form]'),
        checkIfGroupOptionExists: async (optionText) => await FormFields.checkIfOptionExists('groupId', optionText, null, '[data-test-task-modal-form]'),
        checkIfOwnerOptionExists: async (optionText) => await FormFields.checkIfOptionExists('ownerId', optionText, null, '[data-test-task-modal-form]'),
        checkIfWorkspaceOptionExists: async (optionText) => await FormFields.checkIfOptionExists('workspaceId', optionText, null, '[data-test-task-modal-form]'),
        selectGroup: async (groupName) => await FormFields.selectSingleByText('groupId', groupName, '[data-test-task-modal-form]'),
        fillCustomParagraph: fillable('[data-test-field-name="customField.cf_custom_paragraph"] textarea'),
        openNotifyBeforeDropdown: clickable('[data-test-task-modal-form] [data-test-field-name="notifyBefore"] .ember-power-select-trigger'),
        selectNotifyNever: clickable('[data-test-field-name="notifyBefore"] [data-option-index="0"]'),
        selectNotify2Hours: clickable('[data-test-field-name="notifyBefore"] [data-option-index="5"]'),
        addToGoogle: clickable('#add-to-google'),
		inputTextSelector: '[data-test-field-name="customField.cf_input_text"] input',
		inputNumASelector: '[data-test-field-name="customField.cf_input_num_a"] input',
		inputNumBSelector: '[data-test-field-name="customField.cf_input_num_b"] input',
		inputDateSelector: '[data-test-field-name="customField.cf_input_date"] input',
		isInputNumBDeleted: isVisible('[data-test-field-name="customField.cf_input_num_b"]'),
		hasFormulaField(formulaName) {
			return Boolean(find(`[data-test-field-name="customField.${formulaName}"]`));
		},
		formulaFieldLabel(formulaName) {
			return find(`[data-test-field-name="customField.${formulaName}"] label`)?.textContent?.trim();
		},
		formulaFieldValue(formulaName) {
			return find(`[data-test-field-name="customField.${formulaName}"] input`)?.value;
		},
		isFormulaFieldReadonly(formulaName) {
			const input = find(`[data-test-field-name="customField.${formulaName}"] input`);
			return input ? (input.disabled || input.readOnly || input.hasAttribute('readonly') || input.getAttribute('aria-readonly') === 'true') : false;
		},
		formulaFieldNumber(formulaName) {
			return parseFloat(this.formulaFieldValue(formulaName));
		}
  }
});

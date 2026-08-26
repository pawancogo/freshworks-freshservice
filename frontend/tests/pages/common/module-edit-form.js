import { create, isVisible, attribute, clickable,
  fillable, collection, value, text, triggerable } from 'ember-cli-page-object';
import { pluralize } from 'ember-inflector';

const createPageObject = (module) => {
	const modulePlural = pluralize(module);

	const SELECTORS = {
		FORM_CONTAINER: `.${modulePlural}-edit-form-container`,
		BTN_EDIT: `[data-test-id="btn-edit-${modulePlural}"]`,
		BTN_CANCEL: '[data-test-id="modal-cancel"]',
		BTN_UPDATE: `[data-test-id="${modulePlural}-edit-form-submit"]`,
		BTN_CLEAR_REQ: '[formserv-field-name="requesterId"] button.ember-power-select-clear-btn',
		FIELDS: {
			scope: `.${modulePlural}-edit-form-container`,
			SUBJECT: '[formserv-field-name="subject"]',
			REQUESTER: '[formserv-field-name="requesterId"]',
			DEPARTMENT: '[formserv-field-name="departmentId"]',
			DESCRIPTION: '[formserv-field-name="description"]',
			ATTACHMENT: `[data-test-id="${modulePlural}-edit-form-attached-files"]`,
			ERROR_FIELD: '.form-field--has-errors',
			DEPT_SEARCH: '.autocomplete-field[formserv-field-name="departmentId"]',
		},
		FIELD_INPUTS: {
			SUBJECT: '[formserv-field-name="subject"] input',
			DESCRIPTION: '.froala-editor-container .fr-element',
			REQUESTER_DD: '[data-test-field-name="requesterId"] .ember-basic-dropdown-trigger',
			REQUESTER_INPUT: '[data-test-field-name="requesterId"] .ember-power-select-search-input'
		},
		MANDATORY: {
			SUBJECT: `[formserv-field-name="subject"] input[required]`,
			REQUESTER: `[formserv-field-name="requesterId"] [aria-required="true"]`,
			DEPARTMENT: `[formserv-field-name="departmentId"] [aria-required="true"]`,
			DESCRIPTION: `[formserv-field-name="description"] .star`,
		},
		ATTACHMENT: {
			LIST: '.attachment-list .list-file-item',
			FILE_NAME: '.file-name',
			FILE_SIZE: '.file-size',
			INPUT: 'input#attach_file',
			DELETE: '.delete-file',
		}
	};

	const ModuleEditFormPageObject = create({

		isFormVisible: isVisible(SELECTORS.FORM_CONTAINER),

		triggerEdit: clickable(SELECTORS.BTN_EDIT),
		triggerCancel: clickable(SELECTORS.BTN_CANCEL),

		hasSubjectField: isVisible(SELECTORS.FIELDS.SUBJECT),
		hasRequesterField: isVisible(SELECTORS.FIELDS.REQUESTER),
		hasDepartmentField: isVisible(SELECTORS.FIELDS.DEPARTMENT),
		hasDescriptionField: isVisible(SELECTORS.FIELDS.DESCRIPTION),
		hasAttachmentField: isVisible(SELECTORS.FIELDS.ATTACHMENT),
		hasErrorsInField: isVisible(SELECTORS.FIELDS.ERROR_FIELD),
		hasDeptSearchField: isVisible(SELECTORS.FIELDS.DEPT_SEARCH),

		updateButtonDisabled: attribute('disabled', SELECTORS.BTN_UPDATE),

		isSubjectMandatory: isVisible(SELECTORS.MANDATORY.SUBJECT),
		isRequesterMandatory: isVisible(SELECTORS.MANDATORY.REQUESTER),
		isDepartmentMandatory: isVisible(SELECTORS.MANDATORY.DEPARTMENT),
		isDescriptionMandatory: isVisible(SELECTORS.MANDATORY.DESCRIPTION),

		clearRequester: clickable(SELECTORS.BTN_CLEAR_REQ),
		fillSubject: fillable(SELECTORS.FIELD_INPUTS.SUBJECT),
		fillDescription: fillable(SELECTORS.FIELD_INPUTS.DESCRIPTION),
		requesterInput: clickable(SELECTORS.FIELD_INPUTS.REQUESTER_DD),
		fillRequester: fillable(SELECTORS.FIELD_INPUTS.REQUESTER_INPUT),
		update: clickable(SELECTORS.BTN_UPDATE),
		errorFields: collection(SELECTORS.FIELDS.ERROR_FIELD, {
			name: attribute('formserv-field-name')
		}),

		subjectValue: value(SELECTORS.FIELD_INPUTS.SUBJECT),
		requesterValue: text(SELECTORS.FIELDS.REQUESTER),
		descriptionValue: text(SELECTORS.FIELD_INPUTS.DESCRIPTION),
		descriptionStyle: attribute('style', SELECTORS.FIELD_INPUTS.DESCRIPTION),

		addAttachment: triggerable('change', SELECTORS.ATTACHMENT.INPUT),
		attachments: collection(SELECTORS.ATTACHMENT.LIST, {
			name: text(SELECTORS.ATTACHMENT.FILE_NAME),
			size: text(SELECTORS.ATTACHMENT.FILE_SIZE),
			delete: clickable(SELECTORS.ATTACHMENT.DELETE)
		})
	});

	return ModuleEditFormPageObject;
};

export default function (module) {
	return createPageObject(module);
}

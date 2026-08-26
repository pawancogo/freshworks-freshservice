import { create, isVisible, attribute, clickable,
    fillable, collection, value, text, triggerable } from 'ember-cli-page-object';
  
  const SELECTORS = {
    BTN_EDIT      : '[data-test-id="btn-edit-changes"]',
    BTN_CANCEL    : '[data-test-id="modal-cancel"]',
    BTN_UPDATE    : '[data-test-id="changes-edit-form-submit"]',
    BTN_CLEAR_REQ : '[formserv-field-name="requesterId"] button.ember-power-select-clear-btn',
    FORM          : '[data-test-field-name="edit-changes-form"]',
    FIELDS        : {
        SUBJECT     : '[formserv-field-name="subject"]',
        REQUESTER   : '[formserv-field-name="requesterId"]',
        DEPARTMENT  : '[formserv-field-name="departmentId"]',
        DESCRIPTION : '[formserv-field-name="description"]',
        ATTACHMENT  : '[data-test-id="changes-edit-form-attached-files"]',
        ERROR_FIELD : '.form-field--has-errors',
        DEPT_SEARCH : '.autocomplete-field[formserv-field-name="departmentId"]',
        DEPT_TRIGGER: '.changes-edit-form-container [formserv-field-name="departmentId"] .ember-power-select-trigger',
    },
    FIELD_INPUTS  : {
        SUBJECT         : '[formserv-field-name="subject"] input',
        DESCRIPTION     : '.froala-editor-container .fr-element',
        IMPACT          : '[formserv-field-name="impact"] .ember-power-select-trigger',
        REQUESTER_DD    : '[data-test-field-name="requesterId"] .ember-basic-dropdown-trigger',
        REQUESTER_INPUT : '[data-test-field-name="requesterId"] .ember-power-select-search-input'
    },
    MANDATORY     : {
        SUBJECT     : `[formserv-field-name="subject"] input[required]`,
        REQUESTER   : `[formserv-field-name="requesterId"] [aria-required="true"]`,
        DEPARTMENT  : `[formserv-field-name="departmentId"] [aria-required="true"]`,
        DESCRIPTION : `[formserv-field-name="description"] .star`,
        DEPT_IN_EDIT: `.changes-edit-form-container [formserv-field-name="departmentId"] [aria-required="true"]`,
        ATTACHMENT  : `.attach-files .attachment-title .star`
    },
    PLACEHOLDER     : {
        SUBJECT     : `[formserv-field-name="subject"] input[placeholder]`,
        REQUESTER   : `[formserv-field-name="requesterId"] input[placeholder]`,
        DEPARTMENT  : `[formserv-field-name="departmentId"] .ember-power-select-placeholder`,
        DEPARTMENT_AUTOCOMPLETE  : `[formserv-field-name="departmentId"] input[placeholder]`,
    },
    HINT: {
        SUBJECT     : `[formserv-field-name="subject"] [data-test-id="form-hint"]`,
        REQUESTER   : `[formserv-field-name="requesterId"] [data-test-id="form-hint"]`,
        DEPARTMENT  : `[formserv-field-name="departmentId"] [data-test-id="form-hint"]`,
        DESCRIPTION : `[formserv-field-name="description"] [data-test-id="form-hint"]`,
    },
    ATTACHMENT    : {
        LIST        : '.changes-edit-form-container .attachment-list .list-file-item',
        FILE_NAME   : '.file-name',
        FILE_SIZE   : '.file-size',
        INPUT       : 'input#attach_file',
        DELETE      : '.delete-file',
        DELETE_UNIQUE : '.changes-edit-form-container .delete-file'
    }
}
  
export default create({
    SELECTORS           : SELECTORS,
  
    triggerEdit         : clickable(SELECTORS.BTN_EDIT),
    triggerCancel       : clickable(SELECTORS.BTN_CANCEL),

    isFormOpen          : isVisible(SELECTORS.FORM),

    hasSubjectField     : isVisible(SELECTORS.FIELDS.SUBJECT),
    hasRequesterField   : isVisible(SELECTORS.FIELDS.REQUESTER),
    hasDepartmentField  : isVisible(SELECTORS.FIELDS.DEPARTMENT),
    hasDescriptionField : isVisible(SELECTORS.FIELDS.DESCRIPTION),
    hasAttachmentField  : isVisible(SELECTORS.FIELDS.ATTACHMENT),
    hasErrorsInField    : isVisible(SELECTORS.FIELDS.ERROR_FIELD),
    hasDeptSearchField  : isVisible(SELECTORS.FIELDS.DEPT_SEARCH),

    updateButtonDisabled : attribute('disabled', SELECTORS.BTN_UPDATE),
    isDepartmentDisabled: attribute('aria-disabled', SELECTORS.FIELDS.DEPT_TRIGGER),
    isAttachmentDisabled: attribute('aria-disabled', SELECTORS.FIELDS.ATTACHMENT),
    isImpactDisabled    : attribute('aria-disabled', SELECTORS.FIELD_INPUTS.IMPACT),
    isDescriptionDisabled : attribute('aria-disabled', SELECTORS.FIELD_INPUTS.DESCRIPTION),
    isAttachmentBtnDisabled : attribute('aria-disabled', SELECTORS.FIELDS.ATTACHMENT),

    isSubjectMandatory     : isVisible(SELECTORS.MANDATORY.SUBJECT),
    isRequesterMandatory   : isVisible(SELECTORS.MANDATORY.REQUESTER),
    isDepartmentMandatory  : isVisible(SELECTORS.MANDATORY.DEPARTMENT),
    isDescriptionMandatory : isVisible(SELECTORS.MANDATORY.DESCRIPTION),
    isDeptInEditFormMandatory: isVisible(SELECTORS.MANDATORY.DEPT_IN_EDIT),
    isAttachmentMandatory  : isVisible(SELECTORS.MANDATORY.ATTACHMENT),
    isAttachmentDeleteVisible : isVisible(SELECTORS.ATTACHMENT.DELETE_UNIQUE),

    clearRequester  : clickable(SELECTORS.BTN_CLEAR_REQ),
    fillSubject     : fillable(SELECTORS.FIELD_INPUTS.SUBJECT),
    fillDescription : fillable(SELECTORS.FIELD_INPUTS.DESCRIPTION),
    requesterInput  : clickable(SELECTORS.FIELD_INPUTS.REQUESTER_DD),
    fillRequester   : fillable(SELECTORS.FIELD_INPUTS.REQUESTER_INPUT),
    update          : clickable(SELECTORS.BTN_UPDATE),
    errorFields     : collection(SELECTORS.FIELDS.ERROR_FIELD, {
        name : attribute('formserv-field-name')
    }),

    subjectValue     : value(SELECTORS.FIELD_INPUTS.SUBJECT),
    requesterValue   : text(SELECTORS.FIELDS.REQUESTER),
    descriptionValue : text(SELECTORS.FIELD_INPUTS.DESCRIPTION),
    descriptionStyle : attribute('style', SELECTORS.FIELD_INPUTS.DESCRIPTION),

    subjectHelpText     : text(SELECTORS.HINT.SUBJECT),
    requesterHelpText   : text(SELECTORS.HINT.REQUESTER),
    descriptionHelpText : text(SELECTORS.HINT.DESCRIPTION),
    departmentDropdownHelpText : text(SELECTORS.HINT.DEPARTMENT),

    subjectPlaceholder     : attribute('placeholder', SELECTORS.PLACEHOLDER.SUBJECT),
    requesterPlaceholder   : attribute('placeholder', SELECTORS.PLACEHOLDER.REQUESTER),
    departmentDropdownPlaceholder : text(SELECTORS.PLACEHOLDER.DEPARTMENT),
    departmentAutoCompletePlaceholder : attribute('placeholder', SELECTORS.PLACEHOLDER.DEPARTMENT_AUTOCOMPLETE),
    
    addAttachment    : triggerable('change', SELECTORS.ATTACHMENT.INPUT),
    attachments      : collection(SELECTORS.ATTACHMENT.LIST, {
        name   : text(SELECTORS.ATTACHMENT.FILE_NAME),
        size   : text(SELECTORS.ATTACHMENT.FILE_SIZE),
        delete : clickable(SELECTORS.ATTACHMENT.DELETE)
    })
  
});
  
import {
    clickable,
    count,
    create,
    triggerable,
    isPresent
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
    SUBSCRIBER_IMPORT_NOTES: '[data-test-id="subscriber-import-notes"]',
    ATTACH_FILE_INPUT: 'input[type=file]',
    ATTACHED_FILE: '[data-test-id="attached-file"]',
    IMPORT_SUBSCRIBERS_LIST: '.ember-modal-footer .btn-primary',
    CHECK_EMAIL_NOTE:'[data-test-id="subscriber-import-notes"] li:nth-child(1)',
    INVALID_FILE_ERROR: '[data-test-field-name="subscribersAttachement"] .form-field--errors',
    CANCEL_SUBSCRIBER_IMPORT: '[data-test-id="modal-cancel"]',
    DELETE_ATTACHED_FILE: '[data-test-id="delete-btn"]'
}

export default create({
    addAttachment: triggerable('change', SELECTORS.ATTACH_FILE_INPUT),
    attachmentsCount: count(SELECTORS.ATTACHED_FILE),
    importSubscriberList: clickable(SELECTORS.IMPORT_SUBSCRIBERS_LIST),
    subscriberImportNotes: isPresent(SELECTORS.SUBSCRIBER_IMPORT_NOTES),
    emailNoteToImportFIle: (SELECTORS.CHECK_EMAIL_NOTE),
    isInvalidFile: SELECTORS.INVALID_FILE_ERROR,
    cancelSubscriberImport: clickable(SELECTORS.CANCEL_SUBSCRIBER_IMPORT),
    deleteAttachedFile: clickable(SELECTORS.DELETE_ATTACHED_FILE)
});
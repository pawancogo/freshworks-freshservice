import { triggerEvent } from '@ember/test-helpers';
import { clickable, fillable, create, isVisible, count, hasClass, text, attribute, collection, property, triggerable } from 'ember-cli-page-object';

export default create({
    conversationActionsExists: isVisible('[data-test-id="conversation-actions-container"]'),
		conversationFailureTriggerExists: collection('.email-delivery-failed-alert'),
		openEmailFailuresList: collection('[data-test-id="email-delivery-failure-review-trigger"]'),
    conversationActions: {
        openReplyEditor: clickable('[data-test-id="ticket-reply-btn"]'),
        openForwardEditor: clickable('[data-test-id="ticket-forward-btn"]'),
        openAddNoteEditor: clickable('[data-test-id="ticket-add-note-btn"]'),

        replyBtnExists: isVisible('[data-test-id="ticket-reply-btn"]'),
        forwardBtnExists: isVisible('[data-test-id="ticket-forward-btn"]'),
        addNoteBtnExists: isVisible('[data-test-id="ticket-add-note-btn"]'),

        triggerReplyEditor: clickable('[data-test-id="ticket-reply-option"]'),
        triggerForwardEditor: clickable('[data-test-id="ticket-forward-option"]'),
        triggerAddNoteEditor: clickable('[data-test-id="ticket-add-note-option"]'),

        replyOptionExists: isVisible('[data-test-id="ticket-reply-option"]'),
        forwardOptionExists: isVisible('[data-test-id="ticket-forward-option"]'),
        addNoteOptionExists: isVisible('[data-test-id="ticket-add-note-option"]'),

        replyEditorExists: isVisible('[data-test-id="reply-editor"]'),
        forwardEditorExists: isVisible('[data-test-id="forward-editor"]'),
        addNoteEditorExists: isVisible('[data-test-id="note-editor"]'),

        moreConvoActionsButtons: collection('[data-test-id=convo-actions-more-btn]'),
        openEditNoteEditor: clickable('[data-test-id="edit-note-link"]'),
        deleteNoteConversation: clickable('[data-test-id="delete-note-link"]'),
    },
    editorFields: {
        clickChangeActionsDropdown: clickable('[data-test-id="change-action-dropdown"]'),

        openCcField: clickable('[data-test-id="show-cc-btn"]'),
        openBccField: clickable('[data-test-id="show-bcc-btn"]'),
        openToField: clickable('[data-test-field-name="to-field"]'),

        clearCcField: clickable('[data-test-id="clear-cc-btn"]'),
        clearBccField: clickable('[data-test-id="clear-bcc-btn"]'),
        clearToField: clickable('[data-test-id="clear-to-btn"]'),

        ccField: isVisible('[data-test-id="cc-field"]'),
        bccField: isVisible('[data-test-id="bcc-field"]'),
        toField: isVisible('[data-test-id="to-field"]'),
        toFieldsCount: count('[data-test-field-name="to-field"] ul li.ember-power-select-multiple-option'),
        limitReachedAlert: text('[data-test-id="fs-alert-id"].limit-reached-alert'),

        hasCcValue: count('[data-test-id="cc-field"] .cc-field ul li.ember-power-select-multiple-option'),
        hasBccValue: count('[data-test-id="bcc-field"] .bcc-field ul li.ember-power-select-multiple-option'),
        hasToValue: count('[data-test-id="bcc-field"] .to-field ul li.ember-power-select-multiple-option'),

        replySubmit: clickable('[data-test-id="reply-submit"]'),
        replyCancel: clickable('[data-test-id="reply-cancel"]'),

        forwardSubmit: clickable('[data-test-id="forward-submit"]'),
        forwardCancel: clickable('[data-test-id="forward-cancel"]'),

        noteSubmit: clickable('[data-test-id="note-submit"]'),
        noteCancel: clickable('[data-test-id="note-cancel"]'),

        sendAndSetStatusDropdown: isVisible('[data-test-id=send-and-set-status-dropdown]'),
        sendAndSetStatusBtn: clickable('[data-test-id=send-and-set-status-button]'),
        sendAndSetAsResolved: clickable('[data-test-link="dropdown-submit-Resolved"]'),

        changeNoteTypeDropdownExists: isVisible('[data-test-field-name=change-note-type]'),

        replySubmitDisabled: hasClass("disabled", '[data-test-id="reply-submit"]'),
        forwardSubmitDisabled: hasClass("disabled", '[data-test-id="forward-submit"]'),
        noteSubmitDisabled: hasClass("disabled", '[data-test-id="note-submit"]'),

        replyEditorText: text('[data-test-id="reply-editor"] .fr-element'),

        autoTranslateFooter: isVisible('[data-test-id="auto-translate-message"]'),
        autoTranslateMessageText: text('[data-test-id="auto-translate-message"]'),
        showTranslation: clickable('[data-test-id="show-translation"]'),
        deleteTranslation: clickable('[data-test-id="delete-translation"]'),
        translatedContent: isVisible('[data-test-id="translated-content"]'),
        translatedError: isVisible('[data-test-id="translation-error"]'),
        deleteTranslationConfirmModal: isVisible('[data-test-id="clear-translation-modal"]'),
        confirmDeleteTranslation: clickable('[data-test-id="modal-submit"]'),

        sendAndSetStatusBtnDisabled: hasClass("disabled", '[data-test-id="send-and-set-status-button"]'),

        satisficationSurveyChkboxVisible: isVisible('[data-test-id="satisfication-survey-chkbox"]'),
        surveyMonkeyChkboxVisible: isVisible('[data-test-id="survey-monkey-chkbox"]'),
        surveySeparator: isVisible('.vertical-separator[data-test-id="both-survey-separator"]'),
        surveyServToggleSwitchVisible: isVisible('.satisfication-survey-state-toggle'),
        surveyServToggleSwitchCheckedVisible: isVisible('.satisfication-survey-state-toggle .checked'),

        replyEditorFill: fillable('[data-test-id="reply-editor"] .fr-element'),
        noteEditorFill: fillable('[data-test-id="note-editor"]  .fr-element'),
        noteEditorText: text('[data-test-id="note-editor"] .fr-element'),
        noteEditorSend: clickable('.btn-send '),
        noteEditorSendDisabled: property("disabled", '.btn-send'),
        addSolutionArticle: clickable('.insert-solution'),
        insertSolutionContent: clickable('.ember-modal-dialog.insert-solution-modal [data-test-id="insert-content-btn"]'),
        cannedResponse: clickable('[data-test-id="reply-canned-response"]'),
        cannedResponseAdd: clickable('[data-test-id="folder-canned-items"] [data-test-id="add-item-btn"]'),
        clickSurveyServToggleSwitch: clickable('.satisfication-survey-state-toggle input'),
        feedbackBtnIsVisible: isVisible('.tkt-feedback-btns')
    },
    attachments: {
        hasAttachments: count('.tkt-editor-attachment-list .attachment-list.valid-size-file-list .list-file-item'),
        hasMaxSizeAttachments: count('.tkt-editor-attachment-list .attachment-list.max-size-file-list .list-file-item'),
        hasSizeError: isVisible('[data-test-id="cumulative-size-error"] .size-error-text'),

        async addAttachment(fileObject) {
                await triggerEvent('input#attach_file', 'change', { files: [new Blob([fileObject])] });
        },

        removeAttachment: clickable('.tkt-editor-attachment-list .attachment-list .list-file-item .delete-file'),
		// removeAttachment: collection('.tkt-editor-attachment-list .attachment-list .list-file-item', {
		// 	deleteFile: clickable('.delete-file')
		// })
        conversationAttachments: collection('[data-test-id=ticket-conversation-cards--wrapper] .attachment-list .list-file-item', {
          hover: triggerable('mouseenter'),
          delete: clickable('button.delete-file')
        }),
    },
    codeInsert: {
        clickInsertCode: clickable('[data-cmd="codeInsert"]'),
        viewCode: clickable('[data-cmd="html"]'),
        viewCodeActive: hasClass('fr-active', '[data-cmd="html"]'),
        insertedCodeCount: count('[rel="highlighter"]'),
        modalExists: isVisible('.froala-insert-code-modal'),
        submit: clickable('.froala-submit-code-insert'),
        fillCode: fillable('.froala-insert-code-modal textarea')
    },
    insertQuotetextButtonClick: clickable('.insert-quoted-text-btn'),
    propertiesDropdownExpanded: isVisible('.ui-accordion-item-expanded', {scope: '.tcpr-prop-section'}),
    propertiesDropdown: text('[data-test-field-name]:first-of-type .ember-power-select-trigger', {scope: '.tcpr-prop-section'}),
    isScenarioButtonVisible: isVisible('.execute-scenario-new'),
    watchingSection: hasClass('watching', '[data-test-id="entity-toggle-watcher"]'),
    watcherSectionVisible: isVisible('.ember-power-select-trigger-multiple-input'),
    loadMoreConversations: isVisible('[data-test-id="load-more-conversations"]'),
    conversationTranslatedMessage: collection('.reply-translated-message'),
    conversationsCount: count('.ticket-conversation-card'),
    scenarioVisible: isVisible('.execute-scenario-modal-header'),
    addTimeModelVisible: isVisible('.ember-modal-header'),
    emailFailureCards: collection('.email-delivery-failure-card'),
		dismissEmailDeliveryFailure: collection('.dismiss-email-failure', {
			isDisabled: attribute('disabled')
		}),
    addTimeModelHeaderText: text('.ember-modal-header h2'),
    activeNavItem: attribute('id', '.active[data-test-multitab-navitem]'),
    hasSRAttachment: isVisible('[data-test-id=attached-file]')

})

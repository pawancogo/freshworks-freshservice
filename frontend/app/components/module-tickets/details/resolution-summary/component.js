import Component from "@glimmer/component";
import { inject as service } from "@ember/service";
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { isEmpty, isPresent } from '@ember/utils';
import { later, cancel } from '@ember/runloop';
import { task } from 'ember-concurrency';
import TimeUtil from 'freshservice/utils/time-util';
import { RESOLUTION_NOTES_FIELD } from 'freshservice/constants/tickets/details';
import { FeedbackFeatureType } from 'freshservice/constants/freddy-feedback/freddy-feedback.enum';

class ResolutionSummaryModel {
    @tracked content;

    constructor(content) {
        this.content = content;
    }
}

// timeout for the resolution summary RTS subscription
const RESOLUTION_SUMMARY_TIMEOUT = 30000;

export default class ResolutionSummaryComponent extends Component {
    @service intl;
    @service store;
    @service currentAccount;
    @service currentUser;
    @service moment;
    @service dateTimeFormats;
    @service flashMessages;
    @service('sockets.ticket-details-freddy-rts') freddyRts;
    @service('tickets') ticketsService;
    @service('freddy/freddy-feedback') freddyFeedback;

    @tracked openEditor = false;
    @tracked generateSummaryInProgress = false;
    @tracked regenerateSummary = false;
    @tracked isEmptyConversationsForFreddy = false;

    resolutionNotesField = RESOLUTION_NOTES_FIELD(this.intl);

    constructor() {
        super(...arguments);

        this.resolutionSummaryModel = new ResolutionSummaryModel(this.resolutionNotesContent);

        // fetch conversations if Freddy is enabled and there is no saved conversations
        if (this.isFreddyEnabled && !this.savedConversationsPresent) {
            this.fetchTicketConversationsTask.perform();
        }
        this.ticketsService?.dynamicNFSFields?.setDynamicNFSFieldValue(this.resolutionNotesField);
    }

    get ticketModel() {
        return this.args.model;
    }

    get isFreddyEnabled() {
        return this.currentAccount.isTicketResolutionNotesEnabled
            && (this.currentAccount.skipFreddyAddonCheck || (this.currentAccount.isFreddyCopilotEnabled && this.currentUser.hasScopedAbilities(['resolution_notes_generator'], this.ticketModel)));
    }

    get resolutionNotesContent() {
        return this.ticketModel.resolutionNotes?.notes_html;
    }

    get isArchived() {
        return this.ticketModel.archived;
    }

    get canEditSummary() {
        return this.currentUser.hasScopedAbilities(['edit_ticket_properties'], this.ticketModel)
            && !this.isArchived
            && !this.ticketModel.deleted
            && !this.ticketModel.spam
            && !this.fetchTicketConversationsTask.isRunning;
    }

    get isDataLoading() {
        return this.fetchTicketConversationsTask.isRunning || this.args.isFormFieldsLoading;
    }

    get loaderDOM() {
        if(this.currentAccount.dewFreddyIconEnabled) {
            return {
                content: `<div class='freddy-loader'>
                    <div class='freddy-rounded'>
                        <img src='/a/assets/images/freddy/freddy-dew.svg' role='presentation' class='ember-svg size-20'>
                    </div>
                    <img src='/a/assets/images/freddy/freddy_loader.svg' class='freddy-loader-img' role='presentation' alt='${this.intl.t('fs.common.loading')}'/>
                </div>`
            }
        }
        else {
            return {
                content: `<div class='freddy-loader'>
                    <div class='freddy-rounded'>
                        <img src='/a/assets/images/freddy/freddy-new.svg' role='presentation' class='ember-svg size-20'>
                    </div>
                    <img src='/a/assets/images/freddy/freddy_loader.svg' class='freddy-loader-img' role='presentation' alt='${this.intl.t('fs.common.loading')}'/>
                </div>`
            }
        }
    }

    get summaryModel() {
        // show loader in editor while summary is being generated
        return this.generateSummaryInProgress && this.isFreddyEnabled
            ? this.loaderDOM
            : this.resolutionSummaryModel;
    }

    get resolvedAt() {
        let date = this.ticketModel.stats.resolved_at;
        if (!date) {
            date = this.ticketModel.stats.closed_at;
        }
        let updatedDateText = TimeUtil.getAbsoluteDateTextWithoutSecs(date, this.moment, this.dateTimeFormats);
        let relativeDateText = TimeUtil.getRelativeDateFromNow(date, this.moment);
        return `${relativeDateText} ${updatedDateText}`;
    }

    get wrapperClass() {
        let className = 'resolution-summary';

        if(this.openEditor) {
            className += ' editor-open';
        } else if (this.ticketModel.resolutionNotes) {
            className += ' summary-exists';
        }
        if(this.brInvalid) {
            className += ' field-error form-field--has-errors';
        }

        return className;
    }

    get editorOpen() {
        return this.args.additionalOps?.editorOpen;
    }

    get isNotesAuthorPresent() {
        return isPresent(this.ticketModel.resolutionNotes?.user);
    }

    /**
     * @description sets summary info eg: Updated by test_user 6 hours ago (Tue, 4 Jul 6:04 AM)
     */
    get summaryInfo() {
        let summaryMeta = this.ticketModel.resolutionNotes;
        let createdAt = summaryMeta?.created_at;
        let updatedAt = summaryMeta?.updated_at;
        let userId = summaryMeta?.user?.id;
        let updatedDateText = TimeUtil.getAbsoluteDateTextWithoutSecs(updatedAt, this.moment, this.dateTimeFormats);
        let relativeDateText = TimeUtil.getRelativeDateFromNow(updatedAt, this.moment);
        let isUpdate = createdAt == updatedAt ? 'no' : 'yes';

        return this.intl.t(
            `fs.tickets.details.${userId ? 'summary_info' : 'summary_info_forgotten_user'}` , {
            isUpdate,
            relativeDate: relativeDateText,
            absoluteDate: updatedDateText,
            userId: userId,
            userName: summaryMeta?.user?.name
        });
    }

    get isNonEditableAndEmptyNotes() {
        return !this.canEditSummary && !this.ticketModel.resolutionNotes;
    }

    get hideTabContents() {
        //If BR hides the field and field doesn't have resolved date then hide the entire tab content since nothing is available to show
        return this.brHidesResolutionNotes && this.ticketModel.isActive;
    }

    get brHidesResolutionNotes() {
        return this.resolutionNotesField.fieldState.hidden;
    }

    get brAllowsResolutionNotesEdit() {
        return this.resolutionNotesField.fieldState.editable !== false;
    }

    get showEditor() {
        return this.openEditor && this.brAllowsResolutionNotesEdit;
    }

    get isResolutionNotesMandatory() {
        return this.resolutionNotesField.fieldState.required;
    }

    get brInvalid() {
        return this.resolutionNotesField.fieldState.inValid;
    }

    get savedConversationsPresent() {
        const conversations = this.store.peekAll('conversation');
        return this.areSavedConversationsPresent(conversations, conversations?.length);
    }

    get disableAddResolutionCTA() {
        return !this.canEditSummary || !this.brAllowsResolutionNotesEdit;
    }

    areSavedConversationsPresent(conversations, count) {
        if (count === 0) {
            return false;
        } else if (count === 1 && conversations.firstObject.isNew) {
            return false; // this 1 conversation is in 'draft' state
        }
        return true;
    }

    // fetching conversations
    @(task(function*() {
        let queryParams = {
            ticket: this.ticketModel.displayId,
            per_page: 1,
        }
        yield this.store.query('conversation', queryParams).then(fetchedConversations => {
            const conversationCount = fetchedConversations.meta?.count;
            this.isEmptyConversationsForFreddy = !this.areSavedConversationsPresent(fetchedConversations, conversationCount);
        }).catch(() => {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        });
    })) fetchTicketConversationsTask

    @action
    updateConversationCheck() {
        this.isEmptyConversationsForFreddy = !this.savedConversationsPresent;
    }

    @action
    setEditorVisibility(visibility = false) {
        this.openEditor = visibility;
        this.resolutionSummaryModel.content = this.resolutionNotesContent;

        if (!visibility) {
            this.args.additionalOps?.resetEditorOpen();
        }
        // on close editor for freddy enabled case
        if(!visibility && this.isFreddyEnabled) {
            this.generateSummaryInProgress = false;
            this.freddyRts.unSubscribeFreddyChannel(null, 'resolutionSummary');
            cancel(this.delayedRtsUnsubscribe);
        }
    }

    // request ticket summary to chat GPT
    generateSummary() {
        let params = {
            regenerate: this.regenerateSummary
        }

        this.ticketModel.generateResolutionNotes(params)
            .then(response => {
                // cached data present in FS BE
                if(response.generated_text) {
                    this.insertGeneratedResponseInSummaryEditor(response);
                }
                // wait for response from RTS
                else {
                    // Unsubscribe from RTS channel post timeout
                    this.delayedRtsUnsubscribe = later(() => {
                        this.freddyRts.unSubscribeFreddyChannel(
                            this.generateSummaryErrorCallback.bind(this),
                            'resolutionSummary'
                        );
                    }, RESOLUTION_SUMMARY_TIMEOUT);
                }
            })
            .catch(() => {
                this.freddyRts.unSubscribeFreddyChannel(
                    this.generateSummaryErrorCallback.bind(this),
                    'resolutionSummary'
                )}
            );
    }

    /*
        insert generated response in summary editor
    */
    insertGeneratedResponseInSummaryEditor(response) {
        this.freddyRts.unSubscribeFreddyChannel(() => {
            let errors = response.errors || {};

            if(Object.keys(errors).length) {
                this.generateSummaryErrorCallback(errors.code);
            } else {
                this.updateSummaryEditorContent(response.generated_text);
                this.generateSummaryInProgress = false;
                this.freddyFeedback.setFeedbackValues(response.prompt_io_trace_id, FeedbackFeatureType.RESOLUTION_GENERATOR, this.ticketModel?.id, 'Ticket');
            }
        }, 'resolutionSummary');
    }

    updateSummaryEditorContent(content) {
        let formattedContent = "";
        const statements = content.split('\n');
        statements.forEach((statement) => {
            if (!isEmpty(statement)) {
                let [title, ...description] = statement.split(':');
                description = description.join(':');
                formattedContent = formattedContent + `<b><i>${title}:</i></b><br><p>${description}</p><br>`;
            }
        });
        this.resolutionSummaryModel.content = formattedContent;
    }

    /* RTS message handler */
    receiveResponseFromRTS(data) {
        let msg = JSON.parse(data.msg);

        cancel(this.delayedRtsUnsubscribe);
        this.insertGeneratedResponseInSummaryEditor(msg);
    }

    /*
        set generation in progress as false and show toaster error
    */
    generateSummaryErrorCallback(errorCode) {
        const errorMessage = this.intl.lookup(`freddy_ai_common.errors.${errorCode}`) ?? this.intl.t('fs.tickets.resolution_summary.resolution_notes_error');
        this.generateSummaryInProgress = false;
        this.flashMessages.danger(errorMessage);
    }

    @action
    openEditorAndFetchSummary(regenerateSummary = false) {
        if (!this.canEditSummary) {
            return;
        }
        this.setEditorVisibility(true);

        if (this.isFreddyEnabled && !this.fetchTicketConversationsTask.isRunning && !this.isEmptyConversationsForFreddy) {
            this.generateSummaryInProgress = true;
            this.regenerateSummary = regenerateSummary;

            /*
                Flow:
                1) subscribe to RTS channel
                2) trigger generate-resolution-notes api call
                3) if cached value present in FS BE, consume response of generate-resolution-notes api call, unsubscribe channel
                and add summary to summary editor
                4) if cached value not present, wait for summary from RTS, unsubscribe channel
                and add summary to summary editor
            */
            this.freddyRts.subscribeFreddyChannel(
                this.generateSummary.bind(this), // triggers generate summary call post RTS channel subscription
                this.receiveResponseFromRTS.bind(this), // RTS message handler method
                'resolutionSummary'
            );
        }
    }

    @action
    onActionCB(actionType) {
        if(actionType == 'update') {
            this.resolutionNotesField.fieldState.inValid = false;
            // this.propertyForm?.triggerBrExecution?.(); -> To be enabled when resolution notes is supported in BR conditions
        }
    }

    willDestroy() {
        super.willDestroy(...arguments);
        this.ticketsService.dynamicNFSFields.resetDynamicNFSFields();
    }

}

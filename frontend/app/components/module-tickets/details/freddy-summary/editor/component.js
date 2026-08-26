import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { isEmpty, isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';

import { handleTicketFormSubmitFailure } from 'freshservice/utils/ticket-details-util';

const SUMMARY_EDITOR_ID = 'ticket-summary-editor';

export default class ModuleTicketsDetailsFreddySummaryEditorComponent extends Component {
    @service conversation;
    @service intl;
    @service flashMessages;

    @service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;
    @service('keyboard-shortcuts.ticket-details') ticketDetailsShortcutsService;
    @service('freddy.addon') freddyAddons;

    @tracked summarySaveInProgress = false;

    froalaEditorInstance = null;
    summaryEditorElementId = SUMMARY_EDITOR_ID;
    isEditAction = isPresent(this.ticketModel.summary);

    constructor() {
        super(...arguments);

        this.bindKeyboardShortcutsContext();
    }

    get ticketModel() {
        return this.args.ticketModel;
    }

    get loaderDOM() {
        return {
            content: `<div class="freddy-shimmer-container">
                <div class="freddy-shimmer-loader"><div class="shimmer-bar-top"></div></div>
                <div class="freddy-shimmer-loader"><div class="shimmer-bar-bottom"></div></div></div>`
        };
    }

    get summaryModel() {
        // show loader in editor whilke summary is being generated
        return this.args.generateSummaryInProgress
            ? this.loaderDOM
            : this.args.summaryModel;
    }

    get froalaFieldOptions(){
        return this.conversation.froalaFieldOptions(this.ticketModel, this.ticketModel.id, 'summary', this.summaryEditorElementId, null, null, this.onFroalaEditorFocus);
    }

    get disableSaveSummary() {
        /*
            froala does html safe of the content inside it, 
            due to which the summary would be present inside an attr "string" once summary is edited from froala
        */
    
        let currentSummary = typeof this.summaryModel.content === 'string'
            ? this.summaryModel.content
            : this.summaryModel.content?.string;

        // check if summary is empty or not changed
        return isEmpty(currentSummary) 
            || (currentSummary === this.ticketModel.summary) 
            || this.summarySaveInProgress 
            || this.args.generateSummaryInProgress;
    }

    // cmd + enter shortcut
    initCtrlEnterService() {
        this.ctrlEnterService.initialize({
            container: `#${this.summaryEditorElementId}`,
            saveCallback: () => {
                !this.disableSaveSummary && this.saveSummaryAction()
            }
        });
    }

    // esc shortcut
    bindKeyboardShortcutsContext() {
        this.ticketDetailsShortcutsService.context = {
            closeCurrentEditor: () => this.conversation.closeCurrentEditor(this.froalaEditorInstance, this.cancel),
            isEditorVisible: () => !!this.froalaEditorInstance
        };
    }

    @action
    onFroalaEditorInsert(editorInstance) {
        this.froalaEditorInstance = editorInstance;

        editorInstance.editor.events.focus();
    }

    @action
    saveSummaryAction() {
        const freddy_generated_content_id = this.freddyAddons.getGeneratedTextId('summary_generator');
        let isUpdate = this.isEditAction ? 'yes' : 'no';
        // discard change in properties pane before summary save
        this.ticketModel.rollbackAttributes();
        this.ticketModel.brExecutor?.setFieldStates(this.ticketModel);
        this.ticketModel.summary = this.summaryModel.content;
        this.ticketModel.freddy_message_id = freddy_generated_content_id;
        this.summarySaveInProgress = true;

        this.ticketModel.save()
            .then(() => {
                this.args.setEditorVisibility(false);
                this.flashMessages.success(this.intl.t('fs.tickets.details.save_summary_success', { isUpdate }));
            })
            .catch((errorResponse) => {
                this.summarySaveInProgress = false;
                handleTicketFormSubmitFailure({
                    flashMessages: this.flashMessages,
                    intl: this.intl,
                    errorResponse,
                });
                this.ticketModel.rollbackAttributes();
            })
    }

    @action
    regenerateSummary(dropdown, isDetailedSummary) {
        this.args.openEditorAndFetchSummary(true, isDetailedSummary);
        dropdown.actions.close(); 
    }

    @action
    cancel() {
      const payload = this.freddyAddons.getTicketMetricsPayload(this.ticketModel.id, 'ticket_summary', 'cancel_clicked');
      this.freddyAddons.logMetricsApi.perform({ path: '/ticket_summary/click', payload });
      this.args.setEditorVisibility(false);
    }

    @action
    onFroalaEditorFocus() {
        this.initCtrlEnterService();
    }

    willDestroy() {
        super.willDestroy(...arguments);

        this.ctrlEnterService.unInitialize();
    }
}

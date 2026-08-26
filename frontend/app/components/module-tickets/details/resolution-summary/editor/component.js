import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { set, action } from '@ember/object';
import { isEmpty, isPresent } from '@ember/utils';
import { htmlSafe } from '@ember/template';
import { tracked } from '@glimmer/tracking';
import { handleTicketFormSubmitFailure } from 'freshservice/utils/ticket-details-util';
import { FeedbackFeatureType } from 'freshservice/constants/freddy-feedback/freddy-feedback.enum';

const SUMMARY_EDITOR_ID = 'resolution-summary-editor';

export default class ModuleTicketsDetailsResolutionSummaryEditorComponent extends Component {
    @service conversation;
    @service intl;
    @service flashMessages;
    @service store;
    @service currentAccount;

    @service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;
    @service('keyboard-shortcuts.ticket-details') ticketDetailsShortcutsService;
    @service('freddy/freddy-feedback') freddyFeedback;

    @tracked summarySaveInProgress = false;

    froalaEditorInstance = null;
    summaryEditorElementId = SUMMARY_EDITOR_ID;
    isEditAction = isPresent(this.resolutionNotesContent);
    featureType = FeedbackFeatureType;

    constructor() {
        super(...arguments);

        this.bindKeyboardShortcutsContext();
    }

    get ticketModel() {
        return this.args.ticketModel;
    }

    get resolutionNotesContent() {
        return this.ticketModel.resolutionNotes?.notes_html;
    }

    get summaryModel() {
        return this.args.summaryModel;
    }

    get froalaFieldOptions(){
        return this.conversation.froalaFieldOptions(this.ticketModel, this.ticketModel.id, 'summary', this.summaryEditorElementId, null, null, this.onFroalaEditorFocus);
    }

    get currentSummary() {
        /*
            froala does html safe of the content inside it,
            due to which the summary would be present inside an attr "string" once summary is edited from froala
        */
        return typeof this.summaryModel.content === 'string'
            ? this.summaryModel.content
            : this.summaryModel.content?.string;
    }

    get disableSaveSummary() {
        // check if summary is empty or not changed
        return isEmpty(this.currentSummary)
            || (this.currentSummary === this.resolutionNotesContent)
            || this.summarySaveInProgress
            || this.args.generateSummaryInProgress;
    }

    // Flush the latest Froala content into the model so that
    // saveSummaryAction always sees up-to-date HTML, even when
    // the debounced contentChanged event hasn't fired yet.
    syncEditorContent() {
        const froalaComponent = this.froalaEditorInstance;
        const editor = froalaComponent?.editor;
        if (editor) {
            const rawContent = htmlSafe(editor.html.get());
            const content = froalaComponent.getLightThemeContent(rawContent);
            set(this.summaryModel, 'content', content);
        }
    }

    // cmd + enter shortcut
    initCtrlEnterService() {
        this.ctrlEnterService.initialize({
            container: `#${this.summaryEditorElementId}`,
            saveCallback: () => {
                this.syncEditorContent();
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
		onUpdateSummary(fieldObject, fieldName, safeString) {
			set(fieldObject, fieldName, safeString);
			safeString = safeString?.toString();
			if (isEmpty(safeString) && this.displayFeedbackButtons) {
				this.clearFeedbackValues();
			}
		}

		@action
		clearFeedbackValues() {
			this.freddyFeedback.clearFeedbackValues();
		}

		get displayFeedbackButtons() {
			return this.freddyFeedback.featureType === FeedbackFeatureType.RESOLUTION_GENERATOR;
		}

    @action
    onFroalaEditorInsert(editorInstance) {
        this.froalaEditorInstance = editorInstance;

        editorInstance.editor.events.focus();
    }

    @action
    saveSummaryAction() {
        this.syncEditorContent();
        let isUpdate = this.isEditAction ? 'yes' : 'no';
        this.summarySaveInProgress = true;

        // set BR field states
        this.ticketModel.brExecutor?.setFieldStates(this.ticketModel);
        const br_validation_excludes = this.ticketModel.br_validation_excludes;
        let params = {
            'resolution_notes': this.currentSummary
        }
        // Send response_suggested when user saves AI-generated resolution notes
        // displayFeedbackButtons already tracks if content is AI-generated (featureType === RESOLUTION_GENERATOR)
        if (this.displayFeedbackButtons) {
            params.response_suggested = true;
        }
        if (br_validation_excludes) {
            params['br_validation_excludes'] = br_validation_excludes;
        }

        this.ticketModel.updateResolutionNotes(params)
            .then((ticket) => {
                this.store.pushPayload(ticket);//Push the resolution notes obj resp to store to update UI
                this.args.onActionCB?.('update');
                this.args.setEditorVisibility(false);
                if (this.displayFeedbackButtons) {
                    this.freddyFeedback.clearFeedbackValues();
                }
                this.flashMessages.success(this.intl.t('fs.tickets.resolution_summary.save_resolution_success', { isUpdate }));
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
    regenerateSummary(dropdown) {
        this.args.openEditorAndFetchSummary(true);
        dropdown.actions.close();
    }

    @action
    cancel() {
        this.args.setEditorVisibility(false);
    }

    @action
    onFroalaEditorFocus() {
        this.initCtrlEnterService();
    }

    willDestroy() {
        super.willDestroy(...arguments);

        this.ctrlEnterService.unInitialize();
        this.clearFeedbackValues();
    }
}

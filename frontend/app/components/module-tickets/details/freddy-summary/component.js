import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { later, cancel } from '@ember/runloop';

class SummaryModel {
    @tracked content;

    constructor(content) {
        this.content = content;
    }
}

// timeout for the ticket summary RTS subscription
const TICKET_SUMMARY_TIMEOUT = 30000;
const INSUFFICIENT_CONTEXT_ERROR = 'insufficient_context';

export default class ModuleTicketsDetailsFreddySummaryComponent extends Component {
    delayedRtsUnsubscribe = null;
    summaryGenerateButtonTitle = "fs.tickets.details.copilot_summarize_title";

    @tracked showEditor = false;
    @tracked regenerateSummary = false;
    @tracked generateSummaryInProgress = false;
    @tracked isDetailedSummary = false;
    @tracked showFullSummary = false;

    @service intl;
    @service flashMessages;
    @service('sockets.ticket-details-freddy-rts') freddyRts;
    @service personalizedOnboarding;
    @service('freddy.addon') freddyAddons;
    @service store;

    constructor() {
        super(...arguments);

        this.summaryModel = new SummaryModel(this.ticketModel.summary);
    }

    get ticketModel() {
        return this.args.ticketModel;
    }

    get summaryTitle() {
        // Show the default title when the summary exists and it's not currently being generated
        if (this.ticketModel?.summary && !this.generateSummaryInProgress) {
            return this.intl.t('fs.common.summary.title');
        // Show "Updating Summary" when the summary exists but outdated
        } else if (this.ticketModel?.summaryMeta?.outdated) {
            return this.intl.t('fs.tickets.details.updating_summary');
        // Show "Regenerating Summary" when the summary is being regenerated
        } else if (this.regenerateSummary) {
            return this.intl.t('fs.tickets.details.regenerating_summary');
        }
        // Show "Generating Summary" when a summary is being generated for the first time
        return this.intl.t('fs.tickets.details.generating_summary');
    }

    /*
        request ticket summary to chat GPT 
    */
    generateSummary() {
        let params = {
            regenerate: this.regenerateSummary,
            detailed: this.isDetailedSummary
        }

        this.ticketModel.generateTicketSummary(params)
            .then(response => {
                // cached data present in FS BE
                if(response.generated_text || response.ticket?.summary) {
                    this.insertGeneratedResponseInSummaryEditor(response);
                }
                // wait for response from RTS
                else {
                    // Unsubscribe from RTS channel post timeout
                    this.delayedRtsUnsubscribe = later(() => {
                        this.freddyRts.unSubscribeFreddyChannel(
                            this.generateSummaryErrorCallback.bind(this),
                            'summary'
                        );
                    }, TICKET_SUMMARY_TIMEOUT);
                }

                if (this.personalizedOnboarding.isPersonalizedOnboardingEnabled) {
                    const param = {
                        recommended_features: {
                            ticketing: {
                                ai_incident_management: true
                            }
                        }
                    }
                    this.personalizedOnboarding.saveOnboardingProgress(param);
                }
            })
            .catch((error) => {
                let errorResponse = error.errors[0]?.detail?.message;
                if (errorResponse === INSUFFICIENT_CONTEXT_ERROR) {
                    this.freddyRts.unSubscribeFreddyChannel(
                        this.generateSummaryErrorCallback(errorResponse),
                        'summary'
                    )
                } else {
                    this.freddyRts.unSubscribeFreddyChannel(
                        this.generateSummaryErrorCallback.bind(this),
                        'summary'
                    )
                }
            });
    }

    /*
        insert generated response in summary editor 
    */
    insertGeneratedResponseInSummaryEditor(response) {
        const generatedTextId = response?.prompt_io_trace_id;
        this.showFullSummary = true;
        this.freddyAddons.setGeneratedTextId('summary_generator', generatedTextId);
        this.freddyRts.unSubscribeFreddyChannel(() => {
            let errors = response.errors || {};

            if(Object.keys(errors).length) {
                this.generateSummaryErrorCallback(errors.code);
            } else {
                let content = response.generated_text;
                const ticket = response.ticket;

                if (ticket?.summary) {
                    this.store.pushPayload({
                        'ticket': {
                            id: this.ticketModel.id,
                            summary: ticket.summary,
                            summary_meta: ticket.summary_meta,
                            summary_lang: ticket.summary_lang
                        }
                    });
                    content = ticket.summary;
                }
                this.updateSummaryEditorContent(content);
                this.generateSummaryInProgress = false;
            }
        }, 'summary');
    }

    updateSummaryEditorContent(content) {
        this.summaryModel.content = content.replaceAll('\n', '<br>');

        // Hide the editor as generated summary is auto-saved.
        this.setEditorVisibility(false);
    }

    /*
        RTS message handler
    */
    receiveResponseFromRTS(data) {
        let msg = JSON.parse(data.msg);

        cancel(this.delayedRtsUnsubscribe);
        this.insertGeneratedResponseInSummaryEditor(msg)
    }

    /*
        set generation in progress as false and show toaster error
    */
    generateSummaryErrorCallback(errorCode) {
        const errorMessage = this.intl.lookup(`freddy_ai_common.errors.${errorCode}`) ?? this.intl.t('fs.tickets.details.summary_error');

        this.generateSummaryInProgress = false;
        this.setEditorVisibility(false);
        this.flashMessages.danger(errorMessage);
    }

    @action
    setEditorVisibility(visibility = false) {
        this.showEditor = visibility;
        this.summaryModel.content = this.ticketModel.summary;

        // on close editor
        if(!visibility) {
            this.generateSummaryInProgress = false;
            this.freddyRts.unSubscribeFreddyChannel(null, 'summary');
            cancel(this.delayedRtsUnsubscribe);
        }
    }

    @action
    openEditorAndFetchSummary(regenerateSummary = false, isDetailedSummary = false) {
        this.setEditorVisibility(true);
        this.generateSummaryInProgress = true;
        this.regenerateSummary = regenerateSummary;
        this.isDetailedSummary = isDetailedSummary;

        /*
            Flow:
            1) subscribe to RTS channel
            2) trigger generate-ticket-summary api call
            3) if cached value present in FS BE, consume response of generate-ticket-summary api call, unsubscribe channel 
            and add summary to summary editor
            4) if cached value not present, wait for summary from RTS, unsubscribe channel 
            and add summary to summary editor
        */
        this.freddyRts.subscribeFreddyChannel(
            this.generateSummary.bind(this), // triggers generate summary call post RTS channel subscription
            this.receiveResponseFromRTS.bind(this), // RTS messge handler method
            'summary'
        );
    }
}

import Component from '@glimmer/component';
import TimeUtil from 'freshservice/utils/time-util';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

const UPDATE_INFO_INTERVAL = 60000; // 1min;
const DETAILS_TAB_NAME = 'details';

export default class ModuleTicketsDetailsFreddySummaryCardComponent extends Component {
    @service intl;
    @service moment;
    @service flashMessages;
    @service conversation;
    @service marketplaceAdapter;

    updateInfoInterval = UPDATE_INFO_INTERVAL;
    isContentShorterThanMaxHeight = false;

    @tracked summaryInfo = '';
    @tracked toggleConfirmDelete = false;
    
    constructor() {
        super(...arguments);

        this.setSummaryInfo();
    }

    get ticketModel() {
        return this.args.ticketModel;
    }

    get canForward() {
        return this.conversation.forwardTicketPermission(this.ticketModel);
    }

    get canAddNote() {
        return !this.marketplaceAdapter.interfaceFormProperties.ticket['note-hidden'];
    }

    // update relative time info in the card only when in details tab
    get updateInfoTimerPaused() {
        return this.args.currentTab?.name !== DETAILS_TAB_NAME;
    }

    get canEditOutdatedSummary() {
        return (this.args.canEditSummary || this.args.canGenerateSummary) && this.ticketModel.summaryMeta.outdated;
    }

    get actionsList() {
        return [{
            name: 'regenerate',
            label: 'fs.tickets.details.regenerate_summary',
            privilege: this.args.canEditSummary
        }, {
            name: 'forward',
            label: 'fs.tickets.conversations.forward',
            privilege: this.canForward
        }, {
            name: 'edit',
            label: 'fs.common.edit',
            privilege: this.args.canEditSummary
        }, {
            name: 'delete',
            label: 'fs.common.delete',
            privilege: this.args.canEditSummary
        }];
    }

    /**
     * @description sets summary info eg: Updated by test_user 6 hours ago (Tue, 4 Jul 6:04 AM)
     */
    @action
    setSummaryInfo() {
        let summaryMeta = this.ticketModel.summaryMeta;
        let relativeDateText = TimeUtil.getRelativeDateFromNow(summaryMeta?.updated_at, this.moment);
        let isFreddyGenerated = summaryMeta?.updated_by?.name === 'System';
        
        this.summaryInfo = this.intl.t(
            `fs.tickets.details.${isFreddyGenerated ? 'summary_generated_copilot' : 'summary_generated_user'}`, {
            relativeDate: relativeDateText,
            userId: summaryMeta?.updated_by?.id,
            userName: summaryMeta?.updated_by?.name
        });
    }

    @action
    edit() {
        this.args.setEditorVisibility(true);
    }

    @action
    delete() {
        this.toggleConfirmDelete = true;
    }

    @action
    async deleteConfirmation() {        
        this.toggleConfirmDelete = false;
        // Rollback any change in properties pane before ticket save
        this.ticketModel.rollbackAttributes();
        this.ticketModel.summary = '';

        this.ticketModel.save()
            .then(this.flashMessages.success(this.intl.t('fs.tickets.details.delete_summary_success')))
            .catch(() => {
                this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
                this.ticketModel.rollbackAttributes();
            });
    }

    @action
    calculateHeight(element) {
        if (!this.canEditOutdatedSummary) {
            return;
        }
        const minHeight = 30, maxHeight = 60, elementHeight = element.getBoundingClientRect().height;

        this.isContentShorterThanMaxHeight = elementHeight < maxHeight;
        /**
         * Adjusts the height of the given element based on its content.
         * If the content height is less than 60px, truncate the height to 30px.
         * If the content height is 60px or more, set the height to 60px.
         */
        element.style.height = this.isContentShorterThanMaxHeight ? `${minHeight}px` : `${maxHeight}px`;
        element.style.overflow = 'hidden';
    }

    get ticketSummaryPlainText() {
      const el = document.querySelector('.freddy-summary-card .card-content');
      return el.innerText || el.textContent;
    }
}

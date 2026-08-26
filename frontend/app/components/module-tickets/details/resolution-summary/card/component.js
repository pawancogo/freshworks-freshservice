import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';

export default class ModuleTicketsDetailsResolutionSummaryCardComponent extends Component {
    @service intl;
    @service flashMessages;
    @service store;
    @service moment;
    @service dateTimeFormats;

    @tracked toggleConfirmDelete = false;

    get ticketModel() {
        return this.args.ticketModel;
    }

    get resolutionNotesContent() {
        return this.ticketModel.resolutionNotes?.notes_html;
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

        // set BR field states
        this.ticketModel.brExecutor?.setFieldStates(this.ticketModel);
        const br_validation_excludes = this.ticketModel.br_validation_excludes;
        let params = {
            'resolution_notes': null
        }
        if (br_validation_excludes) {
            params['br_validation_excludes'] = br_validation_excludes;
        }

        this.ticketModel.updateResolutionNotes(params)
            .then((ticket) => {
                this.store.pushPayload(ticket);//Push the resolution notes obj resp to store to update UI
                this.args.onActionCB?.('delete');
                this.flashMessages.success(this.intl.t('fs.tickets.resolution_summary.delete_resolution_success'))
            })
            .catch(() => {
                this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
                this.ticketModel.rollbackAttributes();
            });
    }

    /**
     * @description sets summary info eg: Updated by test_user 6 hours ago (Tue, 4 Jul 6:04 AM)
     */
    get summaryInfo() {
      const summaryMeta = this.ticketModel.resolutionNotes;
      const createdAt = summaryMeta?.created_at;
      const updatedAt = summaryMeta?.updated_at;
      const userId = summaryMeta?.user?.id;
      const updatedDateText = TimeUtil.getAbsoluteDateTextWithoutSecs(updatedAt, this.moment, this.dateTimeFormats);
      const relativeDateText = TimeUtil.getRelativeDateFromNow(updatedAt, this.moment);
      const isUpdate = createdAt == updatedAt ? 'no' : 'yes';

      return this.intl.t(
          `fs.tickets.details.${userId ? 'summary_info' : 'summary_info_forgotten_user'}` , {
          isUpdate,
          relativeDate: relativeDateText,
          absoluteDate: updatedDateText,
          userId: userId,
          userName: summaryMeta?.user?.name
      });
    }

    get resolutionNotePlainText() {
      const el = document.querySelector('.resolution-summary-card .card-content');
      return el.innerText || el.textContent;
    }
}
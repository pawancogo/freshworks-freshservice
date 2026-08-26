import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class AdminItomOCSEscalationPoliciesDeleteConfirmationModalComponent extends Component {
  @service intl;
  @service flashMessages;

  @action
  deletePolicy() {
    this.args.policyToDelete.destroyRecord({
      adapterOptions: {
        scheduleId: this.args.scheduleId
      }
    }).then(() => {
      this.flashMessages.success(this.intl.t('fs.oncall_schedule.ep.delete_success'));
    }).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.oncall_schedule.ep.delete_failure'));
    })
    this.args.onClose();
  }
}
import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class WorkSchedulesRoute extends Route {
  @service flashMessages;
  @service currentAccount;
  @service currentUser;
  @service('workload') workloadService;

  async beforeModel(transition) {

    try {
      const isPlayGod = this.currentUser.isPlayGod;
      const hasWorkSchedule = this.currentAccount.hasFeature('work_schedule');

      if (!isPlayGod) {
        throw new Error('Access Denied');
      }

      if (hasWorkSchedule) return; // Early exit, skipping workload checks

      // No workload check needed because work_schedule is wrapped in workschedule feature
      
    } catch {
      this.handleError(transition);
    }
  }

  handleError(transition) {
    transition.abort();
    this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
    openUrl('admin_home');
  }
}

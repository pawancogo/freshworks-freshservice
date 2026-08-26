import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class EditRoute extends Route {
  @service store;
  @service flashMessages;


  async model({ schedule_id }) {
    try {
      return await this.store.findRecord('work-schedule', schedule_id);
    } catch {
      this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
      openUrl('a/admin/work-schedules');
    }
  }
}

import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class IndexRoute extends Route {
  @service store;
  @service flashMessages;

  async model() {
    try {
      return this.store.findAll('work-schedule');
    } catch {
      this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
      openUrl('admin_home');
    }
  }

}

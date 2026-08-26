import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class NewRoute extends Route {
  @service store;

  async model() {
    return this.store.createRecord('work-schedule');
  }

}

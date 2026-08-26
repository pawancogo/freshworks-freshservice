import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';

export default class ModuleTicketsCommonCannedResponseItemDescription extends Component {
  @service store;

  description;
  attachments = [];

  constructor() {
    super(...arguments);
    this.fetchDescription.perform();
  }

  @(task(function* () {

    let cannedResponse = yield this.store.findRecord('canned-response', this.args.id);

    this.description = htmlSafe(cannedResponse.contentHtml);
    this.attachments = cannedResponse.attachments;

  }).restartable())
  fetchDescription;

}

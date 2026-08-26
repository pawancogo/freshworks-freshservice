import Component from "@glimmer/component";

import { task, timeout } from 'ember-concurrency';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';

import { openUrlInPjax } from 'freshservice/utils/common';

import {
  ARCHIVAL_URL,
  TICKET_ARCHIVE_AFTER_OPTIONS
} from 'freshservice/constants/admin/data-archival';

export default class DataArchival extends Component {
  @service intl;
  @service fetch;
  @service flashMessages;

  archiveTicketAfterOptions = TICKET_ARCHIVE_AFTER_OPTIONS(this.intl);

  @action
  cancel() {
    openUrlInPjax(ADMIN_ROUTE);
  }

  @task(function* () {

		yield this.fetch.request(ARCHIVAL_URL, {
      method: 'PUT',
      body: {
        archive_ticket_after: this.args.model.archive_ticket_after
      }
    });

    this.flashMessages.success(this.intl.t('fs.module_admin.data_archival.archival_success'));

    yield timeout(1000);

	}).drop() saveConfig;
}

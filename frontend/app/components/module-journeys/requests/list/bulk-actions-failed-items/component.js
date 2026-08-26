import Component from "@glimmer/component";
import { inject as service } from "@ember/service";
import * as commonUtils from 'freshservice/utils/common';
import { action } from '@ember/object';
import { reads } from "macro-decorators";


export default class BulkActionFailedItems extends Component {
  @service intl;
  @service router;

  @reads('args.errorObj') errorObj;

  get modalTitle() {
    const { action, count } = this.errorObj;
    return this.intl.t(`fs.journeys.journey_requests.bulk_actions.error.modal.${action}_title`, { count });
  }

  @action
  openDetailsPage(item) {
    commonUtils.openUrl(this.args.module, item.displayId, true);
  }
}
import Component from '@glimmer/component';
import { reads } from "macro-decorators";
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';
import { JOURNEY_ENTITY_STATUS_MAP } from 'freshservice/constants/module-journeys';

const ENTITY_FIELDS = [
  { key: 'title', labelKey: 'fs.common.title', valueKey: 'title' },
  { key: 'description', labelKey: 'fs.common.description', valueKey: 'description', isContentField: true }
];
const COMPLETED_TASK_STATUS = 3;

export default class TaskEntityComponent extends Component {
  @service fetch;
  @service intl;
  @service flashMessages;
  @service router;
  @service currentUser;
  @service exceptionHandler;
  @service('journey-request') journeyRequestService;

  @reads('args.activity.data') entityData;
  @reads('args.journeyRequestId') journeyRequestId;
  @reads('args.activity') activity;

  entityFields = ENTITY_FIELDS;

  get showMarkAsCompleteBtn() {
    if (this.entityData.status == COMPLETED_TASK_STATUS)
      return false;

    return this.journeyRequestService.canEditRequest && this.activity.status === JOURNEY_ENTITY_STATUS_MAP.in_progress;
  }

  get disableMarkAsCompleteBtn() {
    return this.markActivityCompleted.isRunning;
  }

  @(task(function* () {

    try {
      const updatedTaskResponse = yield this.fetch.request(`employee_journeys/tasks/${this.entityData.displayId}`, {
        method: 'PUT',
        body: { it_task: { status: COMPLETED_TASK_STATUS } }
      });

      this.flashMessages.success(htmlSafe(this.intl.t('fs.journeys.journey_requests.activities.task_complete_success_msg', { activity_title: this.entityData.title })));
      this.activity.set('data.status', updatedTaskResponse.it_task?.status);
      this.args.postMessageToReact?.({ status: JOURNEY_ENTITY_STATUS_MAP.completed });

      this.args.handleBackBtnClick?.();
    } catch (e) {
      this.exceptionHandler.handleException(e);
    }
  }).drop()) markActivityCompleted;
}

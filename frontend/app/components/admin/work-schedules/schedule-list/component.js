import Component from '@glimmer/component';
import translatePaths from 'freshservice/utils/translate-path-value';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { sort } from '@ember/object/computed';
import { inject as service } from '@ember/service';
import { WORK_SCHEDULE_DESCRIPTION } from 'freshservice/constants/work-schedule';

export default class WorkSchedulesScheduleListComponent extends Component {

  @service intl;
  @service store;
  @service flashMessages;
  @service currentAccount;
  WORK_SCHEDULE_DESCRIPTION = WORK_SCHEDULE_DESCRIPTION(this.currentAccount).filter(item => item.showSection);

  @tracked showDeletePopup = false;
  @tracked currentDeleteScheduleId;

    get breadcrumbs() {
        return [
            {
                title: this.intl.t("fs.workload.work_schedule.title")
            }
        ]
    }


  get workScheduleDeletedMessage() {
    return this.intl.t('fs.workload.work_schedule.deleted_work_schedule_message');
  }

  get workScheduleList() {
    return this.args.workScheduleList;
  }

  @sort('workScheduleList', (scheduleA, scheduleB) => scheduleB.createdAt - scheduleA.createdAt)
  sortedWorkScheduleList;

  constructor() {
    super(...arguments);
    translatePaths(this.WORK_SCHEDULE_DESCRIPTION, this.intl);
    this._cleanUpDirtyModel();
  }

  /**
   * Cleans up the dirty model when user navigates to the previous screen
  */
  _cleanUpDirtyModel() {
    this.args.workScheduleList.forEach(scheduleModel => {
      scheduleModel.rollbackAttributes();
    })
  }

  @action
  deleteSchedule() {
    let schedule = this.store.peekRecord('work-schedule', this.currentDeleteScheduleId);
    if (schedule) {
      schedule.destroyRecord().then(() => {
        this.flashMessages.success(this.intl.t('fs.workload.work_schedule.delete_success'));
        this.currentDeleteScheduleId = null;
      }, () => {
        this.flashMessages.danger(this.intl.t('fs.common.try_again_message'));
      })
    }
  }

}
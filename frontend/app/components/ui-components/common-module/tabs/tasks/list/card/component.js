// TASK LIST - CARD
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import { TASKS, TASK_ACTIONS, STACK_RANK_LIMITS } from 'freshservice/constants/common/tasks';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import HandlingStatusInTaskComponent from 'freshservice/components/ui-components/common-module/tabs/tasks/handling-status/component'

export default class EntityDetailsTasksListCardComponent extends HandlingStatusInTaskComponent {
    @service currentAccount;
    @service intl;

    TASK_STATUS = TASKS.TASK_STATUS;
    FILTER_OPTIONS = TASKS.FILTERS_OPTION;
    TASK_ACTIONS = TASK_ACTIONS;
    STACK_RANK_LIMITS = STACK_RANK_LIMITS;
    moduleName = this.args.moduleName;
    currentModalTask = this.args.task;
    isTaskSequencingEnabled = this.args.isTaskSequencingEnabled;
    finishToStartDependency = this.args.finishToStartDependency;
    stackRank = this.currentModalTask.stackRank;
    statusChoices = [];
    actionDisabledTooltipMsg = this.intl.t('fs.tasks.action_disabled_tooltip');

    constructor() {
      super(...arguments);
      if (this.isTaskSequencingEnabled) {
        this.statusChoices = this.args.statusChoices;
        if (this.finishToStartDependency && this.currentModalTask.status !== TASKS.TASK_STATUS.BLOCKED) {
          // If the current status is not 'Blocked', it cannot be changed to 'Blocked'
          this.statusChoices = this.statusChoices.filter(choice => Number(choice.id) !== TASKS.TASK_STATUS.BLOCKED);
        }
      }
    }

    get taskModel() {
      return deepCloneNestedObject(this.currentModalTask);
    }

    get allowDragDrop() {
      return this.isTaskSequencingEnabled && this.args.allowTaskReorder && this.args.editableView;
    }

    get showStatusDropdown() {
      return this.isTaskSequencingEnabled && this.args.isParentModelClosed && (this.args.permissions.tasks.edit || this.args.task.canAllowModify);
    }

    get isStatusFieldDisabled() {
      // Status is not editable if the current status is 'Blocked'
      return (this.isTaskSequencingEnabled && this.finishToStartDependency && this.currentModalTask.status === TASKS.TASK_STATUS.BLOCKED);
    }

    get statusDropdownDisabled() {
      return this.isStatusFieldDisabled || this.args.isDisabledFromMKP || this.args.isEditTaskDisabled;
    }

    get isStackRankDisabled() {
      return !this.allowDragDrop || this.args.isDisabledFromMKP;
    }

    get parentDueType() {
        let parentModel = this.args.parentModel;
        if(this.moduleName === 'change' || this.moduleName === 'release') return parentModel?.plannedEndDate;
        return parentModel?.dueBy;
    }

    get isModernPage() {
        return window.mode === 'modern-ui';
    }

    get isAddTaskBelowDisabled() {
      return this.args.isAddTaskDisabled ||!this.allowDragDrop || this.args.isTaskLimitReached;
    }

    @action
    onStatusFieldChange(task, updatedTask) {
      this.args.onStatusChange(task, Number(updatedTask.status));
    }

    @action
    handleAddTaskBelow(index) {
      !this.isAddTaskBelowDisabled && this.args.addTaskInBetween(index);
    }
}

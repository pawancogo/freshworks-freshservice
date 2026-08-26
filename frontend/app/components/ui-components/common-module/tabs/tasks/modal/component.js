// TASK VIEW MODAL + TASK ADD + TASK DELETE
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, setProperties } from '@ember/object';
import { reads } from 'macro-decorators';

import { TASKS, RESTORE_TIMEOUT, API_TASK_TYPE_MAPPING, TASK_ACTIONS } from 'freshservice/constants/common/tasks';
import { STATUS_CHOICES } from 'freshservice/constants/module-view';
import HandlingStatusInTaskComponent from '../handling-status/component';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

const CLOSED_STATES = {
    'ticket': 5,
    'problem': 3,
    'change': 6,
    'release': 5
}

export default class EntityDetailsTasksModalComponent extends HandlingStatusInTaskComponent {
    STATUS = TASKS.TASK_STATUS;

    @service intl;
    @service store;
    @service infinity;
    @service flashMessages;
    @service fetch;
    @service('tasks') tasksService;
    @service currentAccount;
    @service exceptionHandler;

    @tracked taskList = this.args.taskList ?? [];
    @tracked currentModalTask = this.args.currentTask;
    @tracked currentModalTaskStatus = null;
    @tracked isShowModalOpen = false;
    @tracked isFormModalOpen = false;
    @tracked isDeleteModalOpen = false;
    @tracked searchName = '';
    @tracked isStatusFieldVisible = true;
    @tracked isStatusFieldDisabled = false;
    @tracked brStatusChoices = null;

    @reads('args.moduleName') moduleName;

    skipLoad = this.args.skipLoad ?? false;
    actionDisabledTooltipMsg = this.intl.t('fs.tasks.action_disabled_tooltip');

    get listInstance() {
        return this.args.listInstance;
    }

    get isFirst() {
        // disable previous, if one task was present and moved to another filter, or only one task is present
        if(!this.taskList.length || this.taskList.length === 1) return true;
        return this.taskList?.firstObject?.id === this.currentModalTask?.id;
    }

    get allowEditable() {
        let allowEditTask = false;
        if(this.args.taskListView) {
            if(this.currentModalTask.taskable) {
                let taskableType = API_TASK_TYPE_MAPPING[this.currentModalTask.taskableType];
                allowEditTask = !this.isParentClosed(taskableType, this.currentModalTask.taskable.status.id) && (this.currentModalTask.isEditable || this.currentModalTask.canAllowModify);
            }
        } else {
            allowEditTask = this.args.isParentModelClosed && (this.args.permissions.tasks.edit || this.currentModalTask.canAllowModify);
        }
        return allowEditTask;
    }

    get isLast() {
        // disable next, if one task was present and moved to another filter, or only one task is present
        if(!this.taskList.length || this.taskList.length === 1) return true;
        return !this.taskList?.canLoadMore && (this.taskList?.lastObject?.id === this.currentModalTask?.id);
    }

    get currentIndex() {
        return this.args.taskIndex;
    }

    // Add/edit modals must not close on escape and outside clicks, where as delete & show modals need not.
    get canCloseModalOnOutsideClickOrEscape() {
        return !(this.isFormModalOpen && !this.isDeleteModalOpen && !this.isShowModalOpen);
    }

    get getActiveStatusChoices() {
        if (this.brStatusChoices) {
            // Use Business Rule modified choices (set/remove choices) if available
            return this.brStatusChoices.filter(choice => choice.choice_options?.deleted === "false");
        }

        //Else part will go for project task used in task list
        return this.moduleName ?
                this.getAllStatusChoices.filter(choice => choice.choice_options.deleted === "false"):
                STATUS_CHOICES;
    }

    get showSearchBox() {
        return this.getActiveStatusChoices.length > 10;
    }

    get updatedStatusChoices() {
        let statusChoices = this.getActiveStatusChoices;

        if (this.searchName.trim().length > 0) {
            const searchTerm = this.searchName.trim().toLowerCase();
            const includesCheck = (s) => s.value.toLowerCase().includes(searchTerm);

            return statusChoices.filter(includesCheck);
        }
        return statusChoices;
    }

    get isStatusDropdownDisabled() {
        return this.isDisabledFromMKP || this.args.isEditTaskDisabled || this.isStatusFieldDisabled;
    }

    get isOlaPaused() {
        return  this.currentModalTask.status !== TASKS.TASK_STATUS.CLOSED && this.currentStatusChoiceOption.choice_options.ola_timer === 'false';
    }

		get isDisabledFromMKP() {
			const isShowModal = this.args.modalAction === TASK_ACTIONS.SHOW;
			return isShowModal && this.args.disabledTasksFromMKP?.includes(this.currentModalTask.id);
		}
  
    isParentClosed(taskableType, statusId) {
      return CLOSED_STATES[taskableType] === statusId;
    }

    constructor() {
        super(...arguments);
        this.populateModalDependencies();
        if (this.args.isTaskSequencingEnabled) {
            this.tasksService.updateTaskModal = this.populateModalDependencies.bind(this);
        }
    }

    @(task(function * (task){
        let taskId = task.id;
        let taskDisplayId = task.humanDisplayId;
        let taskableInclude = {};

        if (this.args.includeTaskable) {
            taskableInclude = { include: 'taskable' };
        }

        if(task.isNotFullyLoaded || (!task.taskable && this.args.includeTaskable)) {
            try {
                if (task.projectTask) {
                    task = yield this.fetch.request(`tasks/freshrelease_project_task/${taskDisplayId}`, {
                        method: 'GET'
                    }).then((res) => res.task );
                } else {
                    task = yield this.store.findRecord('task', taskId, {
                        reload: true,
                        ...taskableInclude,
                        adapterOptions: {
                            [`${this.args.moduleName}_id`]: this.args.parentModel.id,
                            moduleName: this.args.moduleName,
                        }
                    })
             
                }
            } catch(err) {
                const errorStatus = err.errors?.[0]?.status;
                let errorMessage = 'fs.errors.something_went_wrong';
                
                if (errorStatus == HTTP_STATUS_CODES.NotFound) {
                    errorMessage =  'fs.common.modules.tasks.task_not_found';
                } else if (errorStatus == HTTP_STATUS_CODES.Forbidden) {
                    errorMessage = 'fs.common.modules.tasks.task_not_accessible';
                }
                
                this.isShowModalOpen = false;
                this.flashMessages.danger(this.intl.t(errorMessage));
                return;
            }
        }

        this.currentModalTask = task;
        this.currentModalTaskStatus = task.statusName;
    }).restartable()) loadSpecificTask;

    populateModalDependencies() {
        const modalPropIdentifier = {
            add: () => {
                this.isFormModalOpen = true;
                this.isEditAction = false;
                this.currentModalTask = this.store.createRecord('task', {
                    description: this.args.taskPreSetDesc
                });
                if (this.args.isTaskSequencingEnabled) {
                    this.hasAnyIncompleteTasks = this.listInstance?.hasAnyIncompleteTasks?.();
                }
            },
            show: () => {
                this.loadSpecificTask.perform(this.args.currentTask);
                this.isShowModalOpen = true;
            },
            edit: () => {
                this.loadSpecificTask.perform(this.args.currentTask);
                this.isFormModalOpen = true;
                this.isEditAction = true;
            },
            delete: () => {
                this.currentModalTask = this.args.currentTask;
                this.isDeleteModalOpen = true;
            }
        };

        modalPropIdentifier[this.args.modalAction]?.();
    }

    @action
    openNestedEditModal(dropdown) {
        dropdown.actions?.close();
        this.isShowModalOpen = false;
        this.isFormModalOpen = true;
        this.isEditAction = true;
    }

    @action
    openDeleteModal(dropdown) {
        dropdown.actions?.close();
        this.isShowModalOpen = false;
        this.isDeleteModalOpen = true;
    }

    @action
    gotoPrevTask() {
        this.args.updateModalTaskIndex(-1);
        this.loadSpecificTask.perform(this.taskList.objectAt(this.currentIndex));
    }

    @action
    gotoNextTask() {
        if(!this.taskList.objectAt(this.currentIndex + 2)) {
            this.listInstance.loadMoreTasks?.(this.taskList);
        }
        this.args.updateModalTaskIndex(1);
        this.loadSpecificTask.perform(this.taskList.objectAt(this.currentIndex));
    }

    @action
    afterSaveCallback(response) {
            let successMsg = this.intl.t(`fs.common.modules.tasks.${this.isEditAction ? 'task_update' : 'task_create'}`);
            if(this.isFormModalOpen) {
                this.isFormModalOpen = false;
                if (response && !this.args.taskListView) {
                    // Response is passed if the `tasks/update` endpoint is called to create or update a task, and we utilize this response to update the task list.
                    this.listInstance.updateTaskList(response.tasks);
                    if (!this.isEditAction) {
                        this.listInstance?.args?.updateTabCount(1);
                    }
                } else if(!this.isEditAction) {
                    let isCurrentPageNotFull = ((this.taskList.currentPage * this.taskList.perPage) > this.taskList.length);
                    // Add to last if page reached infinity and is not full
                    if(this.listInstance.taskStatusInFilter(this.currentModalTask.status) && (isCurrentPageNotFull || this.taskList.reachedInfinity)) {
                        this.taskList = this.infinity.pushObjects(this.taskList, [this.currentModalTask]);
                        this.listInstance?.[`${this.args.moduleName}Model`]?.tasks.pushObject(this.currentModalTask)
                    }
                    this.listInstance?.args?.updateTabCount(1);
                } else if (!this.args.taskListView) {
                    // Edit replaces the already existing record in infinityModel
                    this.listInstance.tasksInfinityModel.replace(this.currentIndex, 1, [this.currentModalTask]);
                    const tasksForFiltering = this.taskList.content;
                    this.listInstance.refilterTasksByStatus(tasksForFiltering);
                }

								if(this.args.moduleName === 'ticket' && !this.args.taskListView) {
									// Response will be present when entire task list is given as response by BE in that case we will send null as data as we cannot know which tasks are updated
									let data = response ? null : this.currentModalTask;
									this.tasksService.publishTaskAddOrUpdateEventToMKP(this.args.page, data, !this.isEditAction);
								}
            }
            this.flashMessages.success(successMsg, { timeout: RESTORE_TIMEOUT });
            this.closeAction()
    }

    @action
    triggerDelete() {
        setProperties(this.listInstance.deletedTask, {
            index: this.currentIndex,
            task: this.currentModalTask
        });
        this.listInstance.deleteTask();
        this.isShowModalOpen = false;
        this.isDeleteModalOpen = false;
        this.closeAction();
    }

    @action
    changeTaskStatus(task, status, dropdown) {
        this.listInstance.onStatusChange(task, +status.id, dropdown);
        this.searchName = '';
        if(this.isShowModalOpen) {
            this.currentModalTaskStatus = status.translated_value;
        }
    }

    @action
    closeAction() {
        //  Note: If the current task type is project it will not have unloadRecord/rollbackAttributes since it's not retrieved from the store
        this.currentModalTask?.id === null ? this.currentModalTask?.unloadRecord?.() : this.currentModalTask?.rollbackAttributes?.();
        this.isShowModalOpen = false;
        this.isFormModalOpen = false;
        this.isDeleteModalOpen = false;
        this.searchName = '';
        this.args.callback();
    }

    @action
    onStatusFieldStateChange({ isVisible, isDisabled, statusChoices }) {
        this.isStatusFieldVisible = isVisible;
        this.isStatusFieldDisabled = isDisabled;
        // Store BR-modified status choices if provided
        this.brStatusChoices = statusChoices || null;
    }
}

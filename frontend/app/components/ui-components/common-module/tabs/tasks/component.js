// TASKS TAB - MODAL + EMPTY STATE + LIST
import Component from '@glimmer/component';

import { A } from '@ember/array';
import { InvalidError, errorsHashToArray } from '@ember-data/adapter/error';
import { tracked } from '@glimmer/tracking';
import { pluralize } from 'ember-inflector';
//eslint-disable-next-line
import { action, get, computed } from '@ember/object';
import { task, timeout } from 'ember-concurrency';
import { run, next, throttle } from '@ember/runloop';
import { inject as service } from '@ember/service';

import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { handleFormSubmitFailure } from 'freshservice/utils/form-field-utils/common';

import { TASKS, RESTORE_TIMEOUT, DELETE_DEBOUNCE, TASK_ACTIONS, TRANSFORM_DELETE_CLASS, TASK_DEPENDENCY_TYPE, MAXIMUM_TASKS_ALLOWED, STACK_RANK_LIMITS } from 'freshservice/constants/common/tasks';

import InfinityModel from 'ember-infinity/lib/infinity-model';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';
import defineCustomModel from 'freshservice/utils/define-custom-model';
import entityCustomField from 'freshservice/models/fragments/entity-task/custom-field';
import extendForMSP from 'freshservice/decorators/extend-for-msp';

// combined module closed states
const CLOSED_STATES = {
    'ticket': 5,
    'problem': 3,
    'change': 6
}

const ExtendedInfinityModel = InfinityModel.extend({
    canLoadMore: true,
    afterInfinityModel(tasks) {
        this.canLoadMore = tasks.meta.has_next;
    },
    buildParams() {
        let params = this._super(...arguments);
        const offset = get(this, 'length');
        if (offset) {
            params['offset'] = offset;
        }
        params['page'] = 1;
        return params;
    }
});

export default class EntityDetailsTasksComponent extends Component {
    TASK_STATUS = TASKS.TASK_STATUS;
    FILTER_OPTIONS = TASKS.FILTERS_OPTION;
    FILTERS = TASKS.FILTERS_TEXT;
    TASK_ACTIONS = TASK_ACTIONS;
    headerTopBar = document.getElementById('header-top-bar');
    pageTitle = document.querySelector('.page-title');

    @service intl;
    @service store;
    @service fetch;
    @service infinity;
    @service currentUser;
    @service flashMessages;
    @service currentAccount;
    @service marketplaceAdapter;
    @service('tasks') tasksService;

    @tracked currentFilterStatus = this.FILTER_OPTIONS.DEFAULT_FILTER_STATUS;
    @tracked setActiveMenu = 'DEFAULT_FILTER_STATUS';
    @tracked currentFilterStatusText = this.intl.t(`fs.common.modules.tasks.${this.currentFilterStatus}`);
    @tracked tasksInfinityModel = null;
    @tracked deletedTask = {};
    @tracked openModal;
    @tracked modalTaskIndex;
    @tracked modalAction;
    @tracked modalTask;
    @tracked modalTaskIsRecent;
    @tracked modalTaskInsertParams;
    @tracked recentAddedTasks = A([]);
    @tracked openTaskModalForMkpAfterDataLoad;
    @tracked entityTaskFields = null;
    @tracked tasksDependencyType = TASK_DEPENDENCY_TYPE.DEFAULT;
    @tracked showDependencyWarning = false;
    @tracked brAddTaskState;
    @tracked brEditTaskState;
    @tracked brDeleteTaskState;
		@tracked disabledTasksFromMKP = A([]);

    // module specific arguments or attributes

    // 1. tickets specific

    //mkp can set new task desc via api
    @tracked taskPreSetDesc = this.args?.additionalOps?.mkpTaskDescFromOtherTabs || '';

    hasTaskBREnabled = this.currentAccount.hasTempFeature('itsm_task_business_rule');
    actionDisabledTooltipMsg = this.intl.t('fs.tasks.action_disabled_tooltip');

    get formFieldsHash() {
        return this.entityTaskFields.reduce((result, field) => {
            result[field.name] = field;
            return result
        }, {});
    }

    initMarketplaceClickActions(options) {
        if(options.field === 'addTask') {
            this.taskPreSetDesc = options.fieldValue || '';
            if(!this.defineTaskModel.isRunning) {
                this.openTaskModal(TASK_ACTIONS.ADD);
            } else {
                if(this.args.moduleName === 'ticket') {
                    //Need to wait till task form fields are loaded before opening add task tab
                    //Edge case on addTask api being called on load of page
                    this.openTaskModalForMkpAfterDataLoad = true;
                }
            }
        }
    }

		onInterfaceEvent(options, actionName) {
			let {field, fieldValue} = options;
			let isSupportedAction = ['disable', 'enable'].includes(actionName);
			if (isSupportedAction && field === 'task' && fieldValue?.task_ids) {
				let taskIds = fieldValue.task_ids;
				taskIds.forEach(taskId => {
					if (taskId) {
						taskId = taskId.toString();
						if (actionName === 'disable') {
							if (!this.disabledTasksFromMKP.includes(taskId)) this.disabledTasksFromMKP.pushObject(taskId);
						} else {
							this.disabledTasksFromMKP.removeObject(taskId);
						}
					}
				});
			}
		}

    constructor() {
        super(...arguments);

        this.FILTER_OPTIONS = { ...this.FILTER_OPTIONS, ...TASKS.TASK_SEQUENCING_FILTERS.OPTION };
        this.FILTERS = { ...this.FILTERS, ...TASKS.TASK_SEQUENCING_FILTERS.TEXT };
        // Making "All Tasks" the default view
        this.currentFilterStatus = this.FILTER_OPTIONS.ALL_FILTER_STATUS;
        this.setActiveMenu = 'ALL_FILTER_STATUS';

        // Initialize business rule states
        if (this.hasTaskBREnabled) {
            this.applyBRStates();
        }

        if (this.isTaskSequencingEnabled) {
            this.tasksDependencyType = this.parentModel.tasksDependencyType;
            // Task Sequencing involves scenarios in which store is pushed and peeked.
            this.store.unloadAll('task');
        }
        this.loadTaskList.perform();
        this.defineTaskModel.perform();
        this.entityTaskFields = this.store.peekAll(`${this.args.moduleName}-task-field`);

        // Restrict mkp addTask event for archived tickets
        if(this.args.moduleName === 'ticket' && !this.parentModel.archived) {
            this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.click, this, this.initMarketplaceClickActions);
        }

				if (this.args.moduleName === 'ticket') {
					this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.interfaceValue, this, this.onInterfaceEvent);

					let taskIdsDisabledBeforeTasksTabRendered = this.marketplaceAdapter.interfaceFormProperties?.ticket?.['task-editable']?.['task_ids'];
					if (taskIdsDisabledBeforeTasksTabRendered) taskIdsDisabledBeforeTasksTabRendered.forEach(taskId => taskId && this.disabledTasksFromMKP.pushObject(taskId.toString()));
				}
    }

    get isModernPage() {
        return window.mode === 'modern-ui';
    }

    get parentModel() {
        // do not pass model, as it becomes confusing when it is passed down to child components
        if(this.args.moduleName === 'ticket') return this.args.model;
        return this.args.parentModel;
    }

    get isAddTaskDisabled() {
        return this.hasTaskBREnabled && this.brAddTaskState?.editable === false;
    }

    get isEditTaskDisabled() {
        return this.hasTaskBREnabled && this.brEditTaskState?.editable === false;
    }

    get isDeleteTaskDisabled() {
        return this.hasTaskBREnabled && this.brDeleteTaskState?.editable === false;
    }   

    get taskCheckboxTooltipPosition() {
        return this.currentUser.isRtl ? 'top-end' : 'top-start';
    }

    get statusChoices() {
        return this.entityTaskFields?.findBy('name', 'status').choices;
    }

    get highestStackRank() {
        let allStackRanks = this.tasksInfinityModel?.mapBy('stackRank');
        return Math.max(...allStackRanks);
    }

    get recentTasksByCurrentFilterStatus() {
        return A(this.filterTasksByStatus(this.recentAddedTasks)).sortBy('createdAt').reverse();
    }

    get tasksByCurrentFilter() {
        return this.tasksInfinityModel?.filter(task => !this.recentTasksByCurrentFilterStatus.includes(task));
    }

    get showBorderLine() {
        return this.tasksByCurrentFilter.length > 0;
    }

    get isParentModelClosed() {
        let isStatusClosed = this.parentModel.currentStatus === CLOSED_STATES[this.args.moduleName];

        // The user should not be able to delete or update tasks after closure. Previously, this behavior is only for Tickets.
        // Once Task Sequencing is enabled, for PCR also, the user should not be able to delete or update tasks after closure.
        return isStatusClosed;
    }

    //eslint-disable-next-line
    @computed('args.currentTab.count')
    get isTaskLimitReached() {
        //  Should not allow creating new tasks if there are more than 100 tasks
        return this.args.currentTab.count >= MAXIMUM_TASKS_ALLOWED;
    }

    //eslint-disable-next-line
    @computed('args.currentTab.count')
    get isTaskSequencingEnabled() {
        if (this.args.currentTab.count > MAXIMUM_TASKS_ALLOWED) {
            //  Task Sequencing related features disabled if there are more than 100 tasks
            return false;
        }
        return true;
    }

    get editableView() {
        // When task sequencing enabled, views other than "All Tasks" is readonly
        return this.currentFilterStatus === this.FILTER_OPTIONS.ALL_FILTER_STATUS;
    }

    get allowTaskReorder() {
        // the user should not be able to reorder tasks via any method after closure of the parent entity / for the archived ticket
        let canReorder = this.isTaskSequencingEnabled && this.args.permissions.tasks.reorder && !this.isParentModelClosed && !this.isEditTaskDisabled;
        return this.args.moduleName === 'ticket' ? (canReorder && !this.parentModel.archived) : canReorder;
    }

    get finishToStartDependency() {
        return this.tasksDependencyType === TASK_DEPENDENCY_TYPE.FINISH_TO_START;
    }

    get finishToStartToggleDisabled() {
        return !this.args.permissions.tasks.editDependency || this.isEditTaskDisabled;
    }

    get tasksForParent() {
        try {
            // causing error in test suite when we try to access tasks, as we have mentioned async false
            // it is expecting the task to be sideloaded along with parent model, but tasks are loaded via separate API call
            return this.parentModel.tasks.filterBy('deleted', false).sortBy('createdAt');
        } catch {
            return [];
        }
    }

    get taskUpdateEndpoint() {
        // The endpoint to be used when task sequencing is enabled, this endpoint returns the task list.
        return `${pluralize(this.args.moduleName)}/${this.parentModel.id}/tasks/update`;
    }

    @extendForMSP()
    get showAddTaskButton() {
        return this.args.permissions?.tasks?.create && !this.isTaskLimitReached;
    }

    @extendForMSP()
    get showAddTaskButtonInEmptyState() {
        return this.args.permissions?.tasks?.create && this.editableView;
    }

    @(task(function* () {
        let params = {
            adapterOptions: {
                moduleName: this.args.moduleName,
                [`${this.args.moduleName}_id`]: this.parentModel.id
            },
            status: TASKS.FLAG_BASED_STATUS_OPTION[this.currentFilterStatus],
            startingPage: TASKS.DEFAULT_PAGE,
            perPage: TASKS.TASKS_PER_PAGE,
        };

        if (this.isTaskSequencingEnabled) {
            //  All tasks will be fetched in one call. Task sequencing requires all tasks to be present in the UI.
            params.perPage = MAXIMUM_TASKS_ALLOWED;
        }
        if (!params.status) {
            // No need to pass empty status in query params ("All tasks" filter)
            delete params.status;
        }

        let tasksInfinityModel = yield this.infinity.model('task', params, ExtendedInfinityModel);
        this.tasksInfinityModel = tasksInfinityModel;
        this.parentModel.tasks.pushObjects(tasksInfinityModel);

        if (this.isTaskSequencingEnabled) {
            //  There are no remaining tasks to load
            this.tasksInfinityModel.reachedInfinity = true;
        }
    }).drop()) loadTaskList;

    /**
     * For task sequencing-related actions on individual tasks, such as drag and drop or stack rank edit,
     * the backend response will have the complete task list. (Since these actions can affect other tasks also)
     * This enables the frontend to update the tasks list without having to make an additional fetch call
     */
    async updateTaskList(updatedTasks) {
        this.store.peekAll('task').forEach((task) => {
            // Unload all tasks from the store to update it with the new `updatedTasks` list
            // Avoid using 'unloadAll' here, as it may not unload all in certain scenarios.
            task.unloadRecord();
        });

        //  Tasks in current view/filter
        let taskInView = this.currentFilterStatus === this.FILTER_OPTIONS.ALL_FILTER_STATUS ?
            updatedTasks : updatedTasks.filter((t) => this.taskStatusInFilter(t.status));
        let taskIdsInView = taskInView.map((task) => task.id.toString());

        run.next(() => {
            this.store.pushPayload({ 'task': updatedTasks });

            let tasks = this.store.peekAll('task');
            let tasksArray = tasks.toArray().filter(task => taskIdsInView.includes(task.get('id')));
            tasksArray.sort((task1, task2) => {
                return task1.stackRank !== task2.stackRank ? task1.stackRank - task2.stackRank : task1.id - task2.id;
            });

            //  Update infinity model
            this.tasksInfinityModel = this.infinity.flush(this.tasksInfinityModel);
            this.tasksInfinityModel.pushObjects(tasksArray);

            if (this.openModal) {
                // To handle update from the status dropdown in the modal. We need to update the modal since the task passed
                // to the modal has been destroyed when the list was updated.
                let openedTask = this.modalTask;
                let updatedTask = this.tasksInfinityModel.findBy('id', openedTask.id);
                this.modalTask = updatedTask;

                this.tasksService.updateTaskModal();
            }
        });
    }

    @(task(function * (taskId){
        yield timeout(RESTORE_TIMEOUT);
        const taskRef = this.store.peekRecord('task', taskId);
        if(taskRef.deleted) {
            taskRef.unloadRecord();
        }
    })) hardRemoveTaskById;

    @(task(function* () {
        yield defineCustomModel({
            fieldsModelName: `${this.args.moduleName}-task-field`,
            customModel: entityCustomField,
            callBack: this.afterTaskModelDefined,
            queryParams: { include_deleted_choices : true }
        }, this.store).then(() => {
            if(this.args.moduleName === 'ticket') {
                //openTaskModalForMkpAfterDataLoad - usecase when the addTask api is triggered on load of mkp app or in a case where getting task-form-field api takes a while to load
                //additionalOps.openAddTaskFromMkp - usecase when the addTask api is triggered from any other tab without tasks tab not being initialised
                if(this.openTaskModalForMkpAfterDataLoad || this.args.additionalOps.openAddTaskFromMkp) {
                    this.openTaskModal(TASK_ACTIONS.ADD);
                    this.openTaskModalForMkpAfterDataLoad = false;
                }
            }
        });
    })) defineTaskModel;

    taskStatusInFilter(updatedStatus) {
        if (this.currentFilterStatus === this.FILTER_OPTIONS.DEFAULT_FILTER_STATUS) {
            // "Unresolved"
            return TASKS.TASK_STATUS.CLOSED !== updatedStatus;
        } else if (this.currentFilterStatus === this.FILTER_OPTIONS.CLOSED_FILTER_STATUS) {
            // "Completed"
            return TASKS.TASK_STATUS.CLOSED === updatedStatus;
        }
        // "All tasks" view
        return true;
    }

    isBlocked(taskId) {
        let task = this.tasksInfinityModel.findBy('id', taskId);
        return task && task.get('status') === TASKS.TASK_STATUS.BLOCKED;
    }

    /**
     * Check if either the predecessor task or the successor task is blocked.
     * This is needed for deciding whether to set the status as blocked when inserting a new task in between.
     */
    isBetweenBlocked(predecessor, successor) {
        return (predecessor && this.isBlocked(predecessor.id)) || (successor && this.isBlocked(successor.id));
    }

    hasAnyIncompleteTasks() {
        // Check if there are any incomplete tasks
        return this.tasksInfinityModel.length > 0 && !this.tasksInfinityModel.every(task => task.get('status') === TASKS.TASK_STATUS.CLOSED);
    }

    getReorderParams(predecessor, successor) {
        return {
            ...(predecessor && { predecessor: { stack_rank: predecessor.stackRank, task_id: Number(predecessor.id) } }),
            ...(successor && { successor: { stack_rank: successor.stackRank, task_id: Number(successor.id) } })
        }
    }

    removeTask(task){
        //some times without doesn't work fine for task, so we use findBy and the do without operation
        const updatedModel = this.tasksInfinityModel.without(this.tasksInfinityModel.findBy('id', task.id));
        this.infinity.replace(this.tasksInfinityModel, updatedModel);
    }

    setFilterStatus(){
        this.setActiveMenu = Object.keys(this.FILTER_OPTIONS).find(key => this.FILTER_OPTIONS[key] === this.currentFilterStatus);
    }

    isRecentAddedTask(id) {
        return this.recentAddedTasks.findBy('id', id) || false;
    }

    addTransformClass(elemId, className) {
        let elem = document.querySelector(elemId);
        if(elem) {
            elem.classList.add(className);
        }
    }

    @action
    onInit() {
        this.args.shortcutCallback?.('tasks');
    }

    @action
    afterTaskModelDefined(params, fields) {
        this.dueDateForAddTask = fields.meta.due_time
    }

    @action
    onStackRankInputChange(taskId, event) {
        let stackRank = Number(event.target.value),
            allStackRanks = this.tasksInfinityModel.mapBy('stackRank'),
            currentStackRank = this.tasksInfinityModel.findBy('id', taskId).stackRank,
            maximumStackRank = this.highestStackRank;

        // Check if the task being updated is a duplicate stack rank
        let countCurrentStackRank = allStackRanks.filter(rank => rank === currentStackRank).length;
        if (countCurrentStackRank > 1) {
            // Example: If the current stack rank is 4, and there are already two tasks with a stack rank of 4, we can allow stack rank of max + 1.
            maximumStackRank += 1;
        }

        let error = false;
        if (stackRank % 1 !== 0 || this.tasksInfinityModel.length === 1) {
            // Handle decimal / single task
            this.flashMessages.danger(this.intl.t('fs.common.modules.tasks.invalid_stack_rank'));
            error = true;
        } else if (!this.finishToStartDependency && stackRank === currentStackRank - 1) {
            // When dependency is not enabled, stack rank cannot be updated to predecessor's stack rank
            this.flashMessages.danger(this.intl.t('fs.common.modules.tasks.invalid_dependency_stack_rank'));
            error = true;
        } else if (stackRank < STACK_RANK_LIMITS.MINIMUM || stackRank > maximumStackRank) {
            // Check whether it's within min and max range
            this.flashMessages.danger(this.intl.t('fs.common.modules.tasks.stack_rank_outside_range', { maximum: maximumStackRank }));
            error = true;
        }
        if (error) {
            // Reset value
            event.target.value = currentStackRank;
            return;
        }
        this.updateTaskBulk.perform(taskId, { stack_rank: stackRank });
    }

    @action
    moveTaskToTop(task, index) {
        this.onTaskDragEnd({ sourceIndex: index, targetIndex: 0, draggedItem: task })
    }

    @action
    moveTaskToBottom(task, index) {
        this.onTaskDragEnd({ sourceIndex: index, targetIndex: this.tasksInfinityModel.length - 1, draggedItem: task })
    }

    @action
    onTaskDragStart({ element }) {
        // This is for scrolling upwards when a task is dragged to the top above the task list view.
        // This is achieved by adding a dragover event listener to the elements above and triggering scrollTo
        // when dragging over those components.
        const scrollUp = () => {
            window.scrollTo({
                top: window.scrollY - 100,
                behavior: 'smooth'
            });
        };

        const handleDragOver = () => {
            // Throttle to prevent multiple scrolling events from stacking up, as 'dragover' will get called multiple times.
            throttle(this, scrollUp, 100);
        };

        const handleDragEnd = () => {
            // Remove event listeners when dragging has ended
            this.headerTopBar?.removeEventListener('dragover', handleDragOver);
            this.pageTitle?.removeEventListener('dragover', handleDragOver);
        };

        // Remove existing dragend event listener if it exists
        element?.removeEventListener('dragend', handleDragEnd);

        // Add event listeners for dragover to the elements positioned above
        this.headerTopBar?.addEventListener('dragover', handleDragOver);
        this.pageTitle?.addEventListener('dragover', handleDragOver);
        // Add event listener for dragend to the element being dragged
        element?.addEventListener('dragend', handleDragEnd);
    }

    @action
    onTaskDragEnd(event) {
        let { sourceIndex, targetIndex, draggedItem } = event;
        let taskId = draggedItem.id, currentStackRank = draggedItem.stackRank, predecessor = null, successor = null;
        if (targetIndex === 0) {
            // First position (Dragged to top)
            successor = this.tasksInfinityModel.objectAt(targetIndex);
        } else if (targetIndex === this.tasksInfinityModel.length - 1) {
            // Last position (Dragged to bottom)
            predecessor = this.tasksInfinityModel.objectAt(targetIndex);
        } else {
            // Middle position (Dragged to somewhere in between top and bottom)
            let predecessorPosition = sourceIndex > targetIndex ? targetIndex - 1 : targetIndex;
            predecessor = this.tasksInfinityModel.objectAt(predecessorPosition);
            successor = this.tasksInfinityModel.objectAt(predecessorPosition + 1);
        }

        if (currentStackRank === predecessor?.stackRank || currentStackRank === successor?.stackRank) {
            // Do nothing when drag-and-drop is happening between tasks of the same stack rank.
            return;
        }

        this.updateTaskBulk.perform(taskId, { reorder_params: this.getReorderParams(predecessor, successor) });
    }

    @action
    applyBRStates() {
        this.brAddTaskState = this.parentModel.brFieldStates?.add_task;
        this.brEditTaskState = this.parentModel.brFieldStates?.edit_task;
        this.brDeleteTaskState = this.parentModel.brFieldStates?.delete_task;
    }

    /**
     * For task sequencing, actions on individual tasks, such as drag and drop or stack rank edit or status update,
     * can affect other tasks' properties (stack rank or status).
     * In such cases, this endpoint can be called since its response will have the entire updated task list.
     */
    @(task(function* (taskId, request, successMessage) {
        yield this.fetch.request(this.taskUpdateEndpoint, {
            method: 'PUT',
            body: {
                id: Number(taskId),
                ...request,
                action: 'update'
            }
        }).then(async (response) => {
            this.flashMessages.success(this.intl.t(successMessage ?? 'fs.common.modules.tasks.task_sequence_update'));
            await this.updateTaskList(response.tasks);

						if (this.args.moduleName === 'ticket') this.tasksService.publishTaskAddOrUpdateEventToMKP(this.args.page, null, false);
        }).catch((errorResponse) => {
            if (errorResponse?.code === 'access_denied') {
                this.flashMessages.danger(this.intl.t('fs.errors.invalid_privilege'));
            } else {
                let error = errorResponse?.errors ? new InvalidError(errorsHashToArray(errorResponse.errors)) : errorResponse;
                handleFormSubmitFailure(this.flashMessages, this.intl, error, this.formFieldsHash);
            }
        });
    }).drop()) updateTaskBulk;

    @action
    getTasksByFilter(filter, dropdown){
        this.currentFilterStatus = this.FILTER_OPTIONS[filter];
        this.setFilterStatus();
        this.currentFilterStatusText = this.intl.t(this.FILTERS[filter]);
        dropdown.actions.close();
        this.tasksInfinityModel = this.infinity.flush(this.tasksInfinityModel);
        this.loadTaskList.perform();
    }

    @action
    deleteTask() {
        const task = this.deletedTask.task;
        let taskId = task.id;
        this.addTransformClass(`#task-${taskId}`, TRANSFORM_DELETE_CLASS);
        let isRecentlyCreated = this.isRecentAddedTask(taskId);
        if(isRecentlyCreated) {
            this.addTransformClass(`#recent-task-${taskId}`, TRANSFORM_DELETE_CLASS);
        }
        const taskHumanDisplayId = task.humanDisplayId;
        // When task sequency sequencing is enabled, a different endpoint is called which passes the updated task list (new stack ranks) as response.
        let url = this.isTaskSequencingEnabled ? this.taskUpdateEndpoint : `${pluralize(this.args.moduleName)}/${this.parentModel.id}/tasks/${taskId}`;
        this.fetch.request(url,
            this.isTaskSequencingEnabled ? { method: 'PUT', body: { id: taskId, action: 'delete' } } : { method: 'DELETE' }
        ).then(async (response) => {
            task.deleted = true;
            await timeout(DELETE_DEBOUNCE);
            this.removeTask(task);
            if(isRecentlyCreated) {
                this.recentAddedTasks = A(this.recentAddedTasks.without(this.recentAddedTasks.findBy('id', task.id)));
            }
            this.flashMessages.success(this.intl.t('fs.common.modules.tasks.task_delete_success_msg',{displayID: taskHumanDisplayId}));
            // When the following flag is cleaned up, some of the above code like `removeTask` and `hardRemoveTaskById` can be removed
            // because the entire list gets updated in updateTaskList.
            if (this.isTaskSequencingEnabled) {
                const taskRef = this.store.peekRecord('task', taskId);
                taskRef?.unloadRecord?.();
                run.next(() => {
                    this.updateTaskList(response.tasks);
                });
            } else {
                this.hardRemoveTaskById.perform(taskId);
            }
            this.deletedTask = {};
            this.args.updateTabCount(-1);
        }).catch((errorResponse) => {
            const error = errorResponse?.errors ? new InvalidError(errorsHashToArray(errorResponse.errors)) : errorResponse;
            handleFormSubmitFailure(this.flashMessages, this.intl, error, this.formFieldsHash);
        });
    }

    @(task(function* (task, taskHumanDisplayId, updatedStatus) {
        if(task.status === updatedStatus) return;

        task.status = updatedStatus;
        let taskId = task.id;

        yield task.save({
            adapterOptions: {
                [`${this.args.moduleName}_id`]: this.parentModel.id,
                moduleName: this.args.moduleName
            }
        }).then(async () => {
            this.flashMessages.success(this.intl.t('fs.common.modules.tasks.task_status_update'), { timeout: RESTORE_TIMEOUT });
            if(!this.taskStatusInFilter(task.status)) {
                let isRecentlyCreated = this.isRecentAddedTask(taskId)
                this.addTransformClass(`#task-${taskId}`, TRANSFORM_DELETE_CLASS);
                if(isRecentlyCreated) {
                    this.addTransformClass(`#recent-task-${taskId}`, TRANSFORM_DELETE_CLASS);
                }
                await timeout(DELETE_DEBOUNCE);
                this.removeTask(task);
            } else {
                const taskNotInFilter = !(this.tasksInfinityModel.findBy('id', taskId));
                if(taskNotInFilter) {
                    let tasksForFiltering = this.tasksForParent;
                    // In show modal, when task is marked as completed. It gets removed from list, when we again
                    // change the task status, it does not reappear in the list
                    if(!this.parentModel.tasks.findBy('id', task.id)) {
                        this.parentModel.tasks.pushObject(task);
                        tasksForFiltering = this.tasksForParent;
                    }
                    this.refilterTasksByStatus(tasksForFiltering);
                } else {
                    let index = this.modalTaskIndex ?? this.tasksInfinityModel.indexOf(task);
                    this.tasksInfinityModel.replace(index, 1, [task]);
                }
            }

						if (this.args.moduleName === 'ticket') this.tasksService.publishTaskAddOrUpdateEventToMKP(this.args.page, task, false);
        }).catch((errorResponse) => {
            task.rollbackAttributes();
            handleFormSubmitFailure(this.flashMessages, this.intl, errorResponse, this.formFieldsHash);
        });
    }).drop()) updateTaskStatus;

    filterTasksByStatus(tasksList) {
        if (this.currentFilterStatus === this.FILTER_OPTIONS.DEFAULT_FILTER_STATUS) {
            // "Unresolved"
            tasksList = tasksList.filter(task => task.status !== this.TASK_STATUS.CLOSED);
        } else if (this.currentFilterStatus === this.FILTER_OPTIONS.CLOSED_FILTER_STATUS) {
            // "Completed"
            tasksList = tasksList.filter(task => task.status === this.TASK_STATUS.CLOSED);
        }
        // "All tasks" view
        return tasksList.sort((task1, task2) => {
            return task1.stackRank !== task2.stackRank ? task1.stackRank - task2.stackRank : task1.id - task2.id;
        });
    }

    refilterTasksByStatus(tasksForFiltering) {
        let updatedModel = tasksForFiltering;
        updatedModel = this.filterTasksByStatus(updatedModel);
        this.infinity.replace(this.tasksInfinityModel, updatedModel);
    }

    @action
    toggleFinishToStartDependency(value) {
        if (value) {
            this.tasksDependencyType = TASK_DEPENDENCY_TYPE.FINISH_TO_START;
            this.showDependencyWarning = true;
        } else {
            this.tasksDependencyType = TASK_DEPENDENCY_TYPE.DEFAULT;
            this.updateFinishToStartDependency.perform(null);
        }
    }

    @action
    closeDependencyWarning() {
        this.tasksDependencyType = TASK_DEPENDENCY_TYPE.DEFAULT;
        this.showDependencyWarning = false;
    }

    @(task(function* (retainCompletedTasks) {
        this.showDependencyWarning = false;
        yield this.parentModel.updateTaskDependency({ dependency_type: this.tasksDependencyType, retain_completed_tasks: retainCompletedTasks })
            .then(async (response) => {
                this.flashMessages.success(this.intl.t(this.tasksDependencyType === TASK_DEPENDENCY_TYPE.FINISH_TO_START
                    ? 'fs.common.modules.tasks.dependency_warning_enabled' : 'fs.common.modules.tasks.dependency_warning_disabled'));
                await this.updateTaskList(response.tasks);
            })
            .catch((errorResponse) => {
                handleFormSubmitFailure(this.flashMessages, this.intl, errorResponse, this.formFieldsHash);
            });
    }).drop()) updateFinishToStartDependency;

    @action
    loadMoreTasks(taskInfinityModel) {
        if(taskInfinityModel.canLoadMore) {
            this.infinity.infinityLoad(taskInfinityModel).then(nextPageTasks => {
                this.parentModel.tasks.pushObjects(nextPageTasks);
            });
        }
    }

    @action
    onKeyDownHandler(task, updatedStatus, ev) {
        if(ev.keyCode === keyStrokes.SPACE) {
            this.updateTaskStatus.perform(task, task.humanDisplayId, updatedStatus);
        }
    }

    @action
    onStatusChange(task, updatedStatus, dropdown) {
        dropdown?.actions?.close();
        if (this.isTaskSequencingEnabled && this.finishToStartDependency) {
            // When Finish to start dependency is enabled, updating the status of one task can impact other tasks, so calling the "bulk update" endpoint
            this.updateTaskBulk.perform(task.id, { status: updatedStatus }, 'fs.common.modules.tasks.task_status_update');
        } else {
            this.updateTaskStatus.perform(task, task.humanDisplayId, updatedStatus);
        }
    }

    @action
    addTaskInBetween(index) {
        let predecessor = this.tasksInfinityModel.objectAt(index);
        let successor = this.tasksInfinityModel.objectAt(index + 1);
        let taskReorderParams = {
            reorderParams: this.getReorderParams(predecessor, successor),
            isBetweenBlocked: this.isBetweenBlocked(predecessor, successor)
        };
        this.openTaskModal(TASK_ACTIONS.ADD, null, null, false, taskReorderParams);
    }

    /**
     * Add a new task OR edit/show/delete an existing task OR add a new task between two existing tasks
     * @param {*} modalAction - ADD or EDIT or SHOW or DELETE
     * @param {*} task - the task that is being edited or deleted
     * @param {*} index - index of the task being edited or deleted
     * @param {*} isRecent - whether editing a "Recently Added" task
     * @param {*} taskReorderParams - required when adding (inserting) a new task between two existing tasks
     */
    @action
    openTaskModal(modalAction, task, index, isRecent = false, taskReorderParams) {
        if (modalAction === this.TASK_ACTIONS.ADD && this.isTaskLimitReached) {
            return;
        }
        this.openModal = true;
        this.modalTaskIndex = index;
        if(isRecent) {
            this.modalTaskIndex = this.tasksInfinityModel.indexOf(task);
            this.modalTaskIsRecent = isRecent;
        }
        this.modalTaskInsertParams = taskReorderParams && taskReorderParams.reorderParams ? taskReorderParams : null;
        this.modalAction = modalAction;
        if(modalAction !== this.TASK_ACTIONS.ADD) {
            this.modalTask = task;
        }
    }

    @action
    openTasksFormModal() {
        if (!this.openModal && this.args.options.openEditorType === 'tasks' && !this.defineTaskModel.isRunning) {
            this.openTaskModal(TASK_ACTIONS.ADD);
            next(() => {
                // openTaskmodal is triggered by setting editortype as task, in same computation as we are setting reset of editortype
                // ember throws validation error and hence moved to next runloop
                this.args.options.resetEditorType();
            });
        }
    }

    @action
    updateModalTaskIndex(index) {
        this.modalTaskIndex =  this.modalTaskIndex + index;
    }

    @action
    callback() {
        this.openModal = false;
        this.modalTask = null;
        this.modalTaskIndex = null;
        this.taskPreSetDesc = '';
    }

    willDestroy() {
        super.willDestroy(...arguments);
        if(this.args.moduleName === 'ticket' && !this.parentModel.archived) {
            this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.click, this, this.initMarketplaceClickActions);
        }

				if(this.args.moduleName === 'ticket') this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.interfaceValue, this, this.onInterfaceEvent);

        this.modalTaskIndex = null;
        this.openModal = false;
    }
}

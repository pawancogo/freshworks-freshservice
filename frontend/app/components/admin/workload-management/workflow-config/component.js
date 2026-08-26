import Component from '@glimmer/component';
import translatePaths from 'freshservice/utils/translate-path-value';

import { A } from '@ember/array';
import { merge } from '@ember/polyfills';
import { tracked } from '@glimmer/tracking';
import { setProperties } from '@ember/object';
import { all, task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';
import { action, set, computed } from '@ember/object';
import { ENTITY_TYPE } from 'freshservice/constants/workload';
import { TCPR_MODULES, TASK_TCPR_MAPPING, WORKLOAD_WORKFLOWS, ITIL_MODULES_MAPPING, getCreateWorkflowEndpoint, getUpdateWorkflowEndpoint } from 'freshservice/constants/workload-admin-settings';

const HEADERS = { Accept: 'application/json; charset=utf-8' };
const ACTIVATE_STATE = 1;
const DEACTIVATE_STATE = 2;

export default class AdminWorkloadManagementWorkflowConfigComponent extends Component {

  @service intl;
  @service fetch;
  @service store;
  @service flashMessages;
  @service currentAccount;
  @service('workload') workloadService;

  @tracked activateCount = 0;
  @tracked taskWorkflows = {};
  @tracked currentModule = A([]);
  @tracked workflowConfigs = A([]);
  @tracked showTaskWorkflowModal = false;
  @tracked createTaskWorkflowBucket = A([]);
  @tracked updateTaskWorkflowBucket = A([]);

  taskWorkflowModuleCount = 4;

  get workflowMappings() {
    return this.args.workloadSettings.workload_settings.workflow_mappings;
  }

  get deactivatedTaskWorkflows() {
    let taskParentModules = [];
    TCPR_MODULES.forEach(module => {
      if (`task_${module}` in this.taskWorkflows && this.taskWorkflows[`task_${module}`].state) {
        this.taskWorkflows[`task_${module}`].parentModule = module;
        taskParentModules.push(this.taskWorkflows[`task_${module}`]);
      }
    })
    return taskParentModules;
  }

  get activatedTaskWorkflows() {
    let taskParentModules = [];
    TCPR_MODULES.forEach(module => {
      if (`task_${module}` in this.taskWorkflows && !this.taskWorkflows[`task_${module}`].state) {
        this.taskWorkflows[`task_${module}`].parentModule = module;
        taskParentModules.push(this.taskWorkflows[`task_${module}`]);
      }
    })
    return taskParentModules;
  }

  get TPCRModules() {
    return this.workloadService.getAllowedEntityTypes().filter(module => (module.value !== 'task' && module.value !== 'project_task'));
  }

  get canActivateTaskWorkflows() {
    return !(this.createTaskWorkflowBucket.length || this.updateTaskWorkflowBucket.length);
  }

  get isTaskWorkflowUpdating() {
    return (this.createWorkflow.isRunning || this.toggleWorkflowState.isRunning);
  }

  get popupActionLabel() {
    return this.activateCount === this.TPCRModules.length ? this.intl.t('fs.common.activate') : this.intl.t('fs.common.update');
  }

  get primaryWorkspace() {
    return this.store.peekAll('workspace').findBy('primary', true)
  }

  constructor() {
    super(...arguments);
    translatePaths(WORKLOAD_WORKFLOWS, this.intl);
    translatePaths(ITIL_MODULES_MAPPING, this.intl);
    this.updateWorkflowModuleState();
  }

  /**
   * Returns the count of workflows based on module type
   * @param {String} type - Module type [ticket | task | change | ...]
   * @return {Number} Returns count based on type
  */
  getDeactivatedCount(type) {
    return type === ENTITY_TYPE.task ? this.intl.t('fs.workload.deactivated_workflows') : this.intl.t('fs.workload.deactivated_workflow');
  }

  /**
   * Generates payload TCPR workflows
   * @param {*} module
   * @return {Object} TCPR workflow payload 
  */
  constructTCPRWorkflowPayload(module) {
    let deactivatedMessage = this.getDeactivatedCount(module.type);
    return {
      id: module.id,
      value: module.type,
      label: ITIL_MODULES_MAPPING[module.type],
      disabled: false,
      state: module.status === ACTIVATE_STATE,
      workspaceId: module.workspace_id,
      plannedStartDateText: module.status === ACTIVATE_STATE ? this.intl.t('fs.workload.workflow_switch_tooltips.activated_state') : deactivatedMessage
    }
  }

  /**
   * Generates the payload for Task workflows
   * @param {number} taskWorkflowCount -> Based on this the toggle for task workflow will be in activated or deactivated state
   * @return {Object} Task workflow payload 
  */
  constructTaskWorkflowPayload(taskWorkflowCount) {
    let availableTaskModules = this.getAvailableTaskModules();
    return {
      value: ENTITY_TYPE.IT_TASK,
      label: ITIL_MODULES_MAPPING[ENTITY_TYPE.IT_TASK],
      disabled: false,
      state: taskWorkflowCount > 0,
      plannedStartDateText: taskWorkflowCount > 0 ? this.intl.t('fs.workload.activated_task_modules', { module: availableTaskModules.pop(), modules: availableTaskModules.join(',  '), many: availableTaskModules.length + 1 }) : this.intl.t('fs.workload.deactivated_workflows')
    }
  }

  /**
   * Shows activatation deactivation, success or failure message
   * @param {Boolean} state
   * @param {String} activationMessage
   * @param {String} deactivationMessage
   * @param {string} [module='']
  */
  showStateChangeMessage(state, activationMessage, deactivationMessage, module = '', success) {
    let flashType = success ? this.flashMessages.success : this.flashMessages.danger;
    state ? flashType(this.intl.t(activationMessage, {
      module: this.intl.t(`fs.modules.${module}`).toLowerCase()
    })) : flashType(this.intl.t(deactivationMessage, {
      module: this.intl.t(`fs.modules.${module}`).toLowerCase()
    }));
  }

  /**
   * Returns array of task workflows that are available for popup updates
   * @return {[]} 
  */
  getAvailableTaskModules() {
    let availableTaskModules = []
    TCPR_MODULES.forEach(module => {
      if (`task_${module}` in this.taskWorkflows && this.taskWorkflows[`task_${module}`].state) {
        availableTaskModules.push(ITIL_MODULES_MAPPING[module].toLowerCase());
      }
    });
    return availableTaskModules;
  }

  /**
   * In popup update this return the toggled state for createBucket and updateBucket modules.
   * @param {[]} bucket - createBukcet -> holds the modules that needs to be created, updateBucket * holds the modules that needs to be updated.
   * @return {[]} Returns a modified array with the state value updated.
  */
  getToggledTaskWorkflowState(bucket) {
    return bucket.map(module => {
      let moduleData = this.taskWorkflows[`task_${module}`];
      return merge(this.taskWorkflows[`task_${module}`], { state: !moduleData.state, parentModule: module })
    });
  }

  /**
   * Handles the workflow payload, existingModules -> will contain the modules that is returned from the configs payload.
   * State and disabled will be used from the existingModules, else it will be defaulted to true and false respectively.
   */
  updateWorkflowModuleState() {
    let existingModules = [];
    let workloadData = [];
    let taskWorkflowCount = 0;
    let hasTaskWorkflow = false;

    this.workflowMappings && this.workflowMappings.forEach(module => {
      if (!module.type.includes('task')) {
        existingModules.push(module.type);
        workloadData.push(this.constructTCPRWorkflowPayload(module));
      }
      else {
        hasTaskWorkflow = true;
        this.taskWorkflows[module.type] = {
          disabled: false, state: module.status === ACTIVATE_STATE, id: module.id, workspaceId: module.workspace_id
        };
        if (module.status === ACTIVATE_STATE) {
          taskWorkflowCount += 1;
        }
      }
    });

    if (hasTaskWorkflow) {
      existingModules.push(ENTITY_TYPE.IT_TASK);
      workloadData.push(this.constructTaskWorkflowPayload(taskWorkflowCount));
    }
    else {
      TCPR_MODULES.forEach(module => {
        this.taskWorkflows[`task_${module}`] = { disabled: false, state: false };
      });
    }

    WORKLOAD_WORKFLOWS.forEach(workflow => {
      if (!existingModules.includes(workflow.value)) {
        setProperties(workflow, {
          disabled: true,
          enabled: false
        })
        this.workflowConfigs.pushObject(workflow);
      }
      else {
        this.workflowConfigs.pushObject(workloadData[existingModules.indexOf(workflow.value)]);
      }
    })
  }

  /**
   * When toggled from popup updates the bucket data accordingly.
   * @param {String} module - task_[ticket | problem | change | release]
   * @param {Event} event - Checkbox event
   */
  handleExistingTaskWorkflows(module, event) {
    if (this.taskWorkflows[`task_${module}`].state !== event.target.checked) {
      this.updateTaskWorkflowBucket.pushObject(module);
    }
    else {
      this.updateTaskWorkflowBucket = A(this.updateTaskWorkflowBucket.without(module));
    }
  }

  /**
   * Pushes to create bucket if it is deleted
   * @param {String} module TCPR tasks.
   */
  handleCreateTaskWorkflows(module) {
    if (!this.createTaskWorkflowBucket.includes(module)) {
      this.createTaskWorkflowBucket.pushObject(module);
    }
    else {
      this.createTaskWorkflowBucket = A(this.createTaskWorkflowBucket.without(module));
    }
  }

  /**
   * After workflow is created update the disabled state.
   * @param {String} module TCPR, tasks
   * @param {integer || null} id
   * @param {boolean} [state=false]
   */
  handlePostWorkflowAction(module, id, state = false, workspaceId) {
    this.workflowConfigs = this.workflowConfigs.map(config => {
      if (config.value === module) {
        setProperties(config, {
          disabled: false,
          state: state,
          id: id,
          workspaceId
        })
        if (id) {
          set(config, 'id', id);
        }
        let availableTaskModules = this.getAvailableTaskModules();
        let deactivatedMessage = this.getDeactivatedCount(module);
        let plannedStartDateText = deactivatedMessage;
        if (module === 'task') {
          set(config, 'state', availableTaskModules.length > 0);
          plannedStartDateText = availableTaskModules.length ? this.intl.t('fs.workload.activated_task_modules', { module: availableTaskModules.pop(), modules: availableTaskModules.join(',  '), many: availableTaskModules.length + 1 }) : this.intl.t('fs.workload.deactivated_workflows');
        }
        else {
          plannedStartDateText = state ? this.intl.t('fs.workload.workflow_switch_tooltips.activated_state') : this.intl.t('fs.workload.deactivated_workflow');
        }
        setProperties(config, {
          plannedStartDateText: plannedStartDateText
        })
      }
      return config;
    });
  }

  @task(function* (module, taskModules = TCPR_MODULES, shouldNavigate = true) {
    try {
      if (module !== 'task') {
        let createdWorkflow = yield this.fetch.request(getCreateWorkflowEndpoint(module), { method: 'POST' }, true);
        yield createdWorkflow.json().then(({ workflow }) => {
          this.currentModule = this.currentModule.without(module);
          this.handlePostWorkflowAction(module, workflow.id, false, workflow.workspace_id);
          this.flashMessages.success(this.intl.t('fs.workload.add_workflow_success', {
            module: this.intl.t(`fs.modules.${module}`).toLowerCase()
          }))
          this.viewWorkflowRoute(module, workflow.id, workflow);
        })
      }
      else {
        yield all(taskModules.map(taskParentModule => this.createTaskWorkflows.perform(taskParentModule))).then(() => {
          this.currentModule = this.currentModule.without(module);
          this.handlePostWorkflowAction(module);
          let updatedTaskWorkflows = this.getToggledTaskWorkflowState(this.createTaskWorkflowBucket);
          shouldNavigate ? this.viewWorkflowRoute(module) : this.toggleWorkflowState.perform(ENTITY_TYPE.IT_TASK, '', true, updatedTaskWorkflows);
        });
      }
    } catch {
      this.flashMessages.danger(this.intl.t('fs.workload.workflow_errors.adding_workflow_error'));
    }
  }).restartable() createWorkflow;

  @action
  findModuleInfo(modules, id, workflowResponse = {}) {
    let config = {};
    this.workflowMappings && this.workflowMappings.forEach(workflow => {
      if (workflow.type === modules) {
        config = workflow;
      }
      else if (modules === 'task' && workflow.type.includes(modules)) {
        config = workflow;
      }
    })

    if (!('workspace_id' in config)) {
      config = workflowResponse;
    }
    return config;
  }

  @task(function* (entity) {
    try {
      let createdTaskWorkflow = yield this.fetch.request(getCreateWorkflowEndpoint(ENTITY_TYPE.IT_TASK), {
        method: 'POST',
        headers: HEADERS,
        body: { task_parent_id: TASK_TCPR_MAPPING[entity] }
      }, true);
      let { workflow } = yield createdTaskWorkflow.json();
      this.taskWorkflows[`task_${entity}`].id = workflow.id;
      this.taskWorkflows[`task_${entity}`].workspaceId = workflow.workspace_id;
    } catch {
      this.flashMessages.danger(this.intl.t('fs.workload.workflow_errors.adding_workflow_error'));
    }
  }) createTaskWorkflows;

  @task(function* (module, id, parentModule, state, workspaceId) {
    const headers = HEADERS;
    yield this.fetch.request(getUpdateWorkflowEndpoint(module, id, workspaceId), {
      method: 'PATCH', headers, body: {
        "wf_base": { "status": state ? ACTIVATE_STATE : DEACTIVATE_STATE }
      }
    }, true);
    this.taskWorkflows[`task_${parentModule}`].state = state;
  }) toggleTaskWorkflowState;

  @task(function* (module, id, state, taskPopupWorkflows) {
    const headers = HEADERS;
    try {
      if (module !== 'task') {
        let workspaceId = this.workflowConfigs.find(workflow => workflow.id === +id);
        workspaceId = workspaceId && workspaceId.workspaceId;
        let updatedWorkflow = yield this.fetch.request(getUpdateWorkflowEndpoint(module, id, workspaceId), {
          method: 'PATCH', headers, body: {
            "wf_base": { "status": state ? ACTIVATE_STATE : DEACTIVATE_STATE }
          }
        }, true);
        yield updatedWorkflow.json();
        this.handlePostWorkflowAction(module, id, state);
      }
      else {
        let toggleWorkflows = state ? this.activatedTaskWorkflows : this.deactivatedTaskWorkflows;
        toggleWorkflows = taskPopupWorkflows ? taskPopupWorkflows : toggleWorkflows;
        yield all(toggleWorkflows.map(workflow => {
          state = taskPopupWorkflows ? workflow.state : state;
          return this.toggleTaskWorkflowState.perform(module, workflow.id, workflow.parentModule, state, workflow.workspaceId)
        }
        ));
        this.handlePostWorkflowAction(module, id, state);
      }
      this.showStateChangeMessage(state, 'fs.workload.activate_workflow_success', 'fs.workload.deactivate_workflow_success', module, true);
      this.showTaskWorkflowModal = false;
      this.handleTaskPopupClose();
    } catch {
      this.showStateChangeMessage(state, 'fs.workload.workflow_errors.activating_workflow_error', 'fs.workload.workflow_errors.deactivating_workflow_error', false);
    }
  }) toggleWorkflowState;

  @action
  viewWorkflowRoute(modules, id, workflow) {
    // Id will be used for TCPR workflows and for task workflows the Id will not be part of the route
    let workflowInfo = this.findModuleInfo(modules, id, workflow);
    let link = id ? `/admin/${modules}_automators/${id}` : `/admin/automators`;
    'workspace_id' in workflowInfo ? link = `ws/${workflowInfo['workspace_id']}${link}` : link;
    // For tasks we will open the workflow page by adding the appendHash parameter
    id ? openUrl(link, null, true) : openUrl(link, null, true, `${modules}_automators`);
  }

  @action
  getTaskModuleState(module) {
    if (`task_${module.value}` in this.taskWorkflows) {
      return this.taskWorkflows[`task_${module.value}`].state;
    }
    return false;
  }

  @action
  initiateWorkflowCreate(module) {
    this.currentModule.pushObject(module);
    this.createWorkflow.perform(module);
  }

  @action
  updateTaskWorkflows() {
    // In the popup modal, 2 two process should be done if the workflow is deleted.
    // Create a workflow if deleted and then activate it or simply activate/deactivate the workflow
    if (this.createTaskWorkflowBucket.length) {
      this.createTaskWorkflowBucket.forEach(module => this.taskWorkflows[`task_${module}`] = { disabled: false, state: false, parentModule: module });
      this.createWorkflow.perform(ENTITY_TYPE.IT_TASK, this.createTaskWorkflowBucket, false);
    }
    //  Only toggles the workflow state, create does not happen.
    if (this.updateTaskWorkflowBucket.length) {
      let togglePopupWorkflows = this.getToggledTaskWorkflowState(this.updateTaskWorkflowBucket);
      this.toggleWorkflowState.perform(ENTITY_TYPE.IT_TASK, '', true, togglePopupWorkflows);
    }
  }

  @action
  trackTaskWorkflows(module, event) {
    event.target.checked ? this.activateCount += 1 : this.activateCount -= 1;
    if (`task_${module}` in this.taskWorkflows) {
      this.handleExistingTaskWorkflows(module, event);
    }
    else {
      this.handleCreateTaskWorkflows(module);
    }
  }

  @action
  handleTaskPopupClose() {
    this.createTaskWorkflowBucket = this.createTaskWorkflowBucket.clear();
    this.updateTaskWorkflowBucket = this.updateTaskWorkflowBucket.clear();
  }

  @action
  openPopup() {
    this.showTaskWorkflowModal = true;
    this.activateCount = 0;
    this.TPCRModules.forEach(module => {
      if (this.getTaskModuleState(module)) {
        this.activateCount += 1;
      }
    });
  }

  @action
  isPartOfPrimaryWorkspace(module) {
    return this.workflowMappings && this.workflowMappings.some((item) => {
      let isSameWorkspace = item.workspace_id === +this.primaryWorkspace.id;
      return isSameWorkspace && (module === 'task' ? item.type.includes(module) : item.type === module)
    });
  }

}
// TASKS SHOW MODAL
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { pluralize } from 'ember-inflector';

import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';

import { getNotifyBeforeValue, DEFAULT_FIELDS_PROPERTY, PLANNED_FIELDS_PROPERTY, TASKS, WORKSPACE_FIELDS_PROPERTY } from 'freshservice/constants/common/tasks';
import HandlingStatusInTaskComponent from '../handling-status/component';
import extendForMSP from 'freshservice/decorators/extend-for-msp';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';
import { BUSINESS_RULES_URL, customFieldNamePrefix, getBRSupportedModules } from 'freshservice/constants/business-rule-executor';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { deepCloneNestedObject } from 'freshservice/utils/common';

export default class EntityDetailsTasksShowComponent extends HandlingStatusInTaskComponent {    
    @service intl;
    @service store;
    @service currentAccount;
    @service fetch;
    @service flashMessages;
    @service('module-fields') moduleFieldsService;
    @service currentUser;
    @service('agents-groups') agentsGroups;
    @service workspaces;
    
    @tracked currentModalTask = this.args.model;
    @tracked moduleName = this.args.moduleName;
    @tracked brFormSchema = null;

    brExecutor = null;
    brModuleType = `${this.args.moduleName}_task`;
    hasBRSupport = this.currentAccount.hasFeature('business_rules') && getBRSupportedModules(this.currentAccount).includes(this.brModuleType);

    constructor() {
        super(...arguments);
        if (this.hasBRSupport) {
            this.initBusinessRules();
        }
    }
    
    get defaultFieldProperty() {
        let fieldPropertyHash = { ...DEFAULT_FIELDS_PROPERTY };
        if(this.currentAccount.hasFeature('workload_management')) {
            fieldPropertyHash = { ...fieldPropertyHash, ...PLANNED_FIELDS_PROPERTY };
        }
        if(this.currentAccount.isMultiWorkspaceMode) {
            fieldPropertyHash = { ...fieldPropertyHash, ...WORKSPACE_FIELDS_PROPERTY };
        }
        return fieldPropertyHash;
    }

    get getNotifyBeforeTime() {
        let result = getNotifyBeforeValue(this.currentModalTask.notifyBefore, this.intl);
        return result;
    }

    get getStatusValue() {
        return this.args.currentModalTaskStatus;
    }

    get model() {
        return this.args.model;
    }

    get agentName() {
        return this.model.agent.name;
    }

    get moduleIcon() {
        let taskableType = MODULE_CONFIG.taskableType[this.currentModalTask.taskableType];
        return `color-${taskableType}`;
    }
  
    get isTaskCompleted() {
        return this.model.status === TASKS.TASK_STATUS.CLOSED;
    }

    get parentUrl() {
        let parentUrl;
        if (this.currentModalTask.taskableType in MODULE_CONFIG.taskableType) {
            let parentModuleName = pluralize(MODULE_CONFIG.taskableType[this.currentModalTask.taskableType]);
            if (parentModuleName === 'tickets') {
                parentUrl = `/a/${parentModuleName}/${this.currentModalTask.taskableDisplayId}`; 
            } else {
                parentUrl = `/itil/${parentModuleName}/${this.currentModalTask.taskableDisplayId}`;
            }
        }
        return parentUrl;
    }

    get taskFields (){
        return this.store.peekAll(`${this.args.moduleName}-task-field`);
    }

    get visibleTaskFields() {
        if (!this.brFormSchema) {
            return this.taskFields;
        }

        return this.taskFields.filter(taskField => {
            const schemaField = this.brFormSchema.fields.find(f => f.name === taskField.name);
            return !schemaField?.hidden;
        });
    }

    @action
    isFieldVisible(fieldName) {
        if (!this.brFormSchema) return true;
        const field = this.brFormSchema.fields.find(f => f.name === fieldName);
        return !field?.hidden;
    }

    @action
    isFieldDisabled(fieldName) {
        const field = this.brFormSchema?.fields.find(f => f.name === fieldName);
        return field?.editable === false;
    }

    get parentDueType() {
        let parentModel = this.args.parentModel;
        if(this.moduleName === 'change' || this.moduleName === 'release') return parentModel?.plannedEndDate;
        return parentModel?.dueBy;
    }

    @extendForMSP()
    get isWorkspaceInactive() {
        return false;
    }

    @action
    getFieldIconClass(taskField, field) {
        let iconClass = taskField.default ? field.iconClass : 'custom-icon';
        if (taskField.name === 'status' && this.isTaskCompleted) iconClass = 'status-icon-green';
        return iconClass;
    }

    @action
    getFieldIcon(taskField, field) {
        return taskField.default ? field.iconUrl : 'task-custom';
    }

    @action
    getDateFormatType(taskField) {
        return !taskField.fieldOptions.date_only ? 'dateTimeAtWithoutDayFormatted' : 'accountDateFormat';
    }

    @action
    reRender(elem, [newTask]) {
        this.currentModalTask = newTask;
    }

    @action
    onStatusChange() {
        // Re-execute BR when status changes (triggered by status dropdown)
        if (this.brExecutor) {
            this.executeBusinessRules();
        }
    }

    initBusinessRules() {
        let url = BUSINESS_RULES_URL({
            moduleType: this.brModuleType,
            cfNamePrefix: customFieldNamePrefix[this.brModuleType].formSchema,
            workspaceId: this.currentAccount.isMultiWorkspaceMode ? (this.model.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID) : PRIMARY_WORKSPACE_DISPLAY_ID,
            formType: 'edit_form',
            moduleId: this.model.id
        });

        return this.fetch.request(url).then((res) => {
            if (!res?.business_rules?.length) return;

            const services = {
                intl: this.intl,
                currentUserData: res?.user || {},
                flashMessages: this.flashMessages,
                moduleFields: this.moduleFieldsService,
                currentAccount: this.currentAccount,
                currentUser: this.currentUser,
                agentsGroups: this.agentsGroups,
                workspaces: this.workspaces,
                workspaceData: res?.workspace || {},
                currentEntity: deepCloneNestedObject(this.model.toJSON())
            };

            const moduleConfig = {
                module: this.brModuleType,
                prefix: customFieldNamePrefix[this.brModuleType],
                getFormField: (fieldName) => this.taskFields.findBy('name', fieldName)
            };

            const brConfig = { business_rules: res.business_rules, services };

            this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);

            // Execute BR on initial load
            this.executeBusinessRules();
        });
    }

    executeBusinessRules() {
        // Create a simple formSchema from taskFields for BR execution
        const formSchema = {
            fields: this.taskFields.map(field => ({
                name: field.name,
                custom: !field.default,
                hidden: false,
                getChoices: field.getChoices
            }))
        };

        this.brExecutor.execute(formSchema, this.currentModalTask, null, true);

        // Store formSchema after BR execution (fields now have hidden property set by BR)
        this.brFormSchema = formSchema;

        if (this.args.onStatusFieldStateChange) {
            const isStatusVisible = this.isFieldVisible('status');
            const isStatusDisabled = this.isFieldDisabled('status');
            this.args.onStatusFieldStateChange({
                isVisible: isStatusVisible,
                isDisabled: isStatusDisabled,
                statusChoices: this.brFormSchema.fields.find(f => f.name === 'status')?.getChoices
            });
        }
    }
}

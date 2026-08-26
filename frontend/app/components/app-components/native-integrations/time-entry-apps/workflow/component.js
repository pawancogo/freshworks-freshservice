
import BaseComponent from '../base/component';
import {
    FORM_SCHEMA,
    API_LIST,
    DEFAULT_JOB_OPTN,
    CREATE_TASK_PAYLOAD,
    UPDATE_TIME_ENTRY_PAYLOAD,
    CREATE_TIME_ENTRY_PAYLOAD,
    CREATE_NEW_JOB_PAYLOAD,
    ASSIGN_JOB
} from 'freshservice/constants/mkp-integrations/time-entry-apps/workflow';
import { set } from '@ember/object';
import { inject as service } from "@ember/service";
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { API_METHOD_TYPES, TIME_ENTRY_ACTIONS, TIMESHEET_APPS, INTEGRATABLE_TYPE } from 'freshservice/constants/mkp-integrations/time-entry-apps/common';
import translatePaths from 'freshservice/utils/translate-path-value';


const appData = {};

const requestPayload = {
    method: API_METHOD_TYPES.get,
    rest_url: null
};

const appName = 'workflow_max';

const requestOptions = {
    domain: API_LIST.host,
    use_server_password: true,
    app_name: appName
};


export default class extends BaseComponent {
    hasTasks = false;
    @service store;
    @service('native-integration') nativeAppService;
    @service flashMessages;
    @service intl;
    @service moment;
    @service intl;

    @tracked showSubmit = false;
    @tracked formSchema = null;
    @tracked currentItem = null;
    constructor() {
        super(...arguments);
        if (this.isEnabled) {
            this.workFlowModel = this.store.createRecord('integrations/workflow');
            this.formSchema = translatePaths(FORM_SCHEMA, this.intl);
            this.loadFormData.perform();
        }
        if (this.actionType === TIME_ENTRY_ACTIONS.edit) {
            this.getWorkFlowItem.perform();
        }
    }

    appWidgetData = async () => {
        try {
            const { widget_data = {} } = await this.nativeAppService.getIntegratedResourcesData(appName, this.moduleId, this.ticketModel.id,false);
            return widget_data;
        } catch (e) {
            return {};
        }
    }
    @action
    onFieldChange(model, field, value) {
        set(model, field, value);
        if (field === 'client') {
            this.loadJobs.perform(value, field);
        }
        else if (field === 'staff' && appData?.staff?.length > 1) {
            this.loadJobs.perform(value, field);
        }
        else if (field === 'job') {
            this.loadTasks.perform(value)
        }
    }

    setFormData(fieldIdx = -1, data = []) {
        set(this.formSchema.fields[fieldIdx], 'getChoices', data);
    }

    @action
    setModelData(fieldName, value) {
        set(this.model, fieldName, value);
    }

    @action
    handleUpdate() {
        if (this.isChecked) {
            super.registerSelf(appName, this);
        }
        else {
            super.unRegisterSelf(appName);
            this.workFlowModel.unloadRecord();
            this.toggleFormFields();
        }
    }
    get isEnabled() {
        return this.args.enabled;
    }

    get actionType() {
        return this.args.actionType;
    }

    get isChecked() {
        return this.args.checked;
    }

    get ticketModel() {
        return this.args.model;
    }

    get timeEntryModel() {
        return this.args.timeEntryModel
    }

    get model() {
        return this.workFlowModel;
    }

    get moduleId() {
        return this.args.moduleId;
    }
    async validate() {
        if (this.actionType === TIME_ENTRY_ACTIONS.edit && !this.isEnabled) return true;
        document.getElementsByClassName('workflow-submit')[0].click();
        await this.model.validate();
        return this.model.validations.isValid;
    }

    @(task(function* (job) {
        const assignPayload = ASSIGN_JOB(this.model, job);
        requestPayload.method = API_METHOD_TYPES.put;
        requestPayload.rest_url = API_LIST.job_assign;
        requestPayload.body = assignPayload;
        yield this.nativeAppService.proxyRequest(requestOptions, requestPayload);
    })) assignJobToStaff;

    @(task(function* () {
        try {
            if (this.model.job !== '-1') return;
            yield this.model.validate();
            const {
                jobName = '',
                jobDescription = '',
                validations
            } = this.model
            if (validations.isValid && jobName && jobDescription) {

                const requestBody = CREATE_NEW_JOB_PAYLOAD(this.model, this.moment);
                requestPayload.rest_url = API_LIST.job_add;
                requestPayload.body = requestBody;
                requestPayload.method = API_METHOD_TYPES.post;
                const { text = '' } = yield this.nativeAppService.proxyRequest(requestOptions, requestPayload);
                let currentJobList = this.formSchema.fields[2].getChoices;
                const { Response } = JSON.parse(text);
                const job = Response?.Job ?? {};
                if (job.ID) {
                    yield this.assignJobToStaff.perform(job);
                    this.toggleFormFields();
                    currentJobList.unshift(job);
                    set(this.formSchema.fields[2], 'getChoices', currentJobList);
                    set(this.model, 'job', job.ID);
                    const successMsg = `${TIMESHEET_APPS.workflow_max.name} ${this.intl.t('fs.integrations.time_entry_apps.workflow.job_create_success')}`
                    this.flashMessages.success(successMsg);
                    this.loadTasks.perform(job.ID);
                }
            }
        } catch (e) {
            const errorMsg = `${TIMESHEET_APPS.workflow_max.name} ${this.intl.t('fs.integrations.time_entry_apps.workflow.job_create_error')}`
            this.flashMessages.danger(errorMsg);
        }
    })) addNewJob;

    @task((function* () {
        let clientList = [];
        try {
            requestPayload.rest_url = API_LIST.client;
            requestPayload.method = 'get';
            requestPayload.body = '';
            const { text = '' } = yield this.nativeAppService.proxyRequest(requestOptions, requestPayload);
            const { Response = {} } = JSON.parse(text);
            if(Response?.Clients?.Client.constructor === Object) {
                clientList.push({...Response?.Clients?.Client})   
            }
            else {
                clientList = Response?.Clients?.Client;
            }
        } 
        finally {
            this.setFormData(0, clientList);
            if(clientList.length) {
                this.setModelData('client', clientList[0].UUID);
                this.loadJobs.perform(clientList[0].UUID, 'client');
            }
        }
    })) loadClients;

    @task((function* () {
        let staffList = [];
        try {
            requestPayload.rest_url = `${API_LIST.staff}`;
            requestPayload.method = 'get';
            requestPayload.body = '';
            const { text = '' } = yield this.nativeAppService.proxyRequest(requestOptions, requestPayload);
            if (text) {
                const { Response = {} } = JSON.parse(text);
                const staff = Response?.StaffList?.Staff ?? [];
                // if current staff type is object push it to staffList
                if (staff.constructor === Object) {
                    staffList.push({
                        ...staff
                    })
                }
                else {
                    staffList = staff;
                }
            }
            appData['staff'] = staffList;
        } catch (e) {
            const errorMsg = `${TIMESHEET_APPS.workflow_max.name} ${this.intl.t('fs.integrations.time_entry_apps.field_data_error')} ${this.intl.t('fs.integrations.time_entry_apps.staff')}`
            this.flashMessages.danger(`${errorMsg}`);
        }

        finally {
            this.setFormData(1, staffList);
            if(staffList.length) {
                this.setModelData('staff', staffList[0].UUID);
                this.loadJobs.perform(staffList[0].UUID, 'staff');
            }
        }

    })) loadStaff;

    @action
    toggleFormFields(isCancelClick = false) {
        this.formSchema.fields.forEach((OBJ, i) => {
            set(this.formSchema.fields[i], 'hidden', !this.formSchema.fields[i].hidden);
        })
        this.showSubmit = !this.showSubmit;

        if(isCancelClick) {
            set(this.model, 'job', '');
        }
    }

    @task((function* (jobId = '') {
        let taskList = [];
        try {
            set(this.model, 'task', null);
            if (!jobId)
                requestPayload.rest_url = `${API_LIST.task}`;
            else {
                requestPayload.rest_url = `${API_LIST.job_detail}/${jobId}`
            }
            if (jobId !== '-1') {
                requestPayload.method = 'get';
                requestPayload.body = '';
                const { text = '' } = yield this.nativeAppService.proxyRequest(requestOptions, requestPayload);

                if (text) {
                    const { Response = {} } = JSON.parse(text);
                    if (jobId) {
                        this.hasTasks = !!Response?.Job?.Tasks?.Task;
                    }
                    const tasks = Response?.TaskList?.Task ?? Response?.Job?.Tasks?.Task ?? null;
                    if (!tasks) {
                        taskList = appData['tasks'];

                    }
                    else {
                        if (tasks.constructor === Array) {
                            taskList.push(...tasks)
                        }
                        else {
                            taskList.push({ ...tasks })
                        }

                    }
                   
                    if (this.hasTasks) {
                        taskList = taskList.filter(({ Completed }) => Completed !== 'true');
                    }
                }
            }
            else {
                this.toggleFormFields();
            }
        } 
        finally {
            this.setFormData(3, taskList);
            if(taskList.length){
                this.setModelData('task', taskList[0].UUID);
            }
            const name = !jobId || jobId !== '-1' ? 'tasks' : `${jobId}tasks`;
            appData[name] = taskList;
        }
    })) loadTasks;

    @task((function* (id = '', field) {
        let jobList = [];
        const { workFlowModel } = this;
        try {
            set(this.model, 'job', null);
            if (appData[`${id}value`]) {
                jobList = appData[`${id}value`];
            }
            else {
                if (field === 'client') {
                    requestPayload.rest_url = `${API_LIST.job}/${id}`;
                } else {
                    requestPayload.rest_url = `${API_LIST.staff_job}/${id}`;
                }
                requestPayload.method = 'get';
                requestPayload.body = '';
                const { text = '' } = yield this.nativeAppService.proxyRequest(requestOptions, requestPayload);
                const { Response = {} } = JSON.parse(text);
                jobList = Response?.Jobs?.Job ?? [];
                if (jobList.constructor === Object) {
                    jobList = [{ ...jobList }];
                }
                jobList = jobList.filter((jobObj) => {
                    const { Assigned = {}, Client } = jobObj;
                    if (workFlowModel.client && workFlowModel.staff) {
                        const { Staff } = Assigned;
                        let list = [];
                        if (Staff && Staff.constructor === Object) {
                            if (Staff.UUID === workFlowModel.staff) {
                                list.push(jobObj)
                            }
                        }
                        else if (Staff && Staff.constructor === Array) {
                            const temp = Staff.filter(({ UUID }) => UUID === workFlowModel.staff);
                            if (temp.length) {
                                list.push(jobObj);
                            }
                        }
                        return Client.UUID === workFlowModel.client && list.length > 0
                    }
                    else {
                        return Client.UUID === workFlowModel.client;
                    }
                })
                jobList.push({ ...DEFAULT_JOB_OPTN });
                appData['jobs'] = jobList;
            }
        }
        finally {
            this.setFormData(2, jobList);
            if(jobList.length) {
                this.setModelData('job', jobList[0].ID);
                this.loadTasks.perform(jobList[0].ID);
            }
            appData[`${id}value`] = jobList;
        }
    })) loadJobs;

    @task((function* () {
        yield this.loadClients.perform();
        yield this.loadStaff.perform();
        yield this.loadTasks.perform();
        if (this.isChecked) {
            this.registerSelf(appName, this);
        }
    })) loadFormData;

    async createNewTask() {
        const taskRequestBody = CREATE_TASK_PAYLOAD(this.model);
        requestPayload.rest_url = API_LIST.add_task;
        requestPayload.body = taskRequestBody;
        requestPayload.method = API_METHOD_TYPES.post;
        return this.nativeAppService.proxyRequest(requestOptions, requestPayload);
    }

    async saveTimeEntryData() {
        try {
            let newTask = {}
            if (!this.hasTasks) {
                const { text = '' } = await this.createNewTask();
                newTask = JSON.parse(text)?.Response ?? {};

            }
            const { 'app_info': appInfo } = await this.appWidgetData();
            const body = CREATE_TIME_ENTRY_PAYLOAD(this.model, this.args.timeEntryModel, this.moment, newTask,appInfo);
            requestPayload.method = API_METHOD_TYPES.post;
            requestPayload.rest_url = API_LIST.time_entry_add;
            requestPayload.body = body;
            if (this.model.isValid) {
                const res = await this.nativeAppService.proxyRequest(requestOptions, requestPayload);
                return res;
            }
        } catch (e) {
            const errorMsg = `${this.intl.t('fs.integrations.time_entry_apps.create_time_entry_error')} ${TIMESHEET_APPS.workflow_max.name}`
            this.flashMessages.danger(`${errorMsg}`);
            return {};
        }
    }

    async updateTimeEntryData(timeEntry) {
        const { timeEntryModel } = this.args;
        const { currentItem } = this;
        const { app_info = {} } = await this.appWidgetData();
        const data = app_info?.integrated_resources ?? [];
        const itemId = this.getItemId(data, timeEntry);
        if (itemId >= 0) {
            requestPayload.method = API_METHOD_TYPES.put;
            requestPayload.rest_url = API_LIST.time_entry_update;
            requestPayload.body = UPDATE_TIME_ENTRY_PAYLOAD(currentItem, timeEntryModel, this.moment, app_info);
            const res = await this.nativeAppService.proxyRequest(requestOptions, requestPayload);
            return res;
        }
        else {
            return await this.saveOnCreate(timeEntry);
        }

    }

    async linkTimeSheetToItem(...params) {
        const [timeEntry, workFlowStatus] = params;
        const { app_info } = await this.appWidgetData();
        const appId = app_info?.application?.id;
        if (workFlowStatus?.UUID) {
            const res = await this.nativeAppService.createIntegratedResource(appId, workFlowStatus?.UUID, timeEntry?.id, INTEGRATABLE_TYPE);
            return res;
        }
        else {
            throw this.intl.t('fs.integrations.time_entry_apps.create_time_entry_error');
        }
    }

    async saveOnCreate(timeEntry) {
        if (this.model.isValid) {
            try {
                const { text = '' } = await this.saveTimeEntryData();
                const res = JSON.parse(text)?.Response ?? {};
                const { Time = {} } = res;
                await this.linkTimeSheetToItem(timeEntry, Time);
                await this.nativeAppService.getIntegratedResourcesData(appName, this.moduleId, this.ticketModel.id);
                return TIMESHEET_APPS.workflow_max.name;
            }
            catch (e) {
                return TIMESHEET_APPS.workflow_max.name;
            }
        }
    }

    async saveOnUpdate(timeEntry) {
        try {
            await this.updateTimeEntryData(timeEntry);
            return TIMESHEET_APPS.workflow_max.name;
        } catch (e) {
            return TIMESHEET_APPS.workflow_max.name;
        }
    }

    @(task(function* () {
        try {
            const { timeEntryModel } = this.args;
            const { app_info = {} } = yield this.appWidgetData();
            const integratedResources = app_info?.integrated_resources ?? [];
            const itemIdx = integratedResources.findIndex(({ local_integratable_id = -1 }) => local_integratable_id === parseInt(timeEntryModel.id));
            if (itemIdx >= 0) {
                requestPayload.rest_url = `${API_LIST.time_entry_get}/${integratedResources[itemIdx].remote_integratable_id}`;
                requestPayload.method = API_METHOD_TYPES.get;
                requestPayload.body = '';
                const { text = '' } = yield this.nativeAppService.proxyRequest(requestOptions, requestPayload);
                const { Time = {} } = JSON.parse(text)?.Response ?? {};
                set(this, 'currentItem', {
                    ...Time
                });
                this.registerSelf(appName, this);
            }
        } catch (e) {
            const errorMsg = `${this.intl.t('fs.integrations.time_entry_apps.get_time_entry_error')} ${TIMESHEET_APPS.workflow_max.name}`
            this.flashMessages.danger(`${errorMsg}`);
        }

    })) getWorkFlowItem;
}
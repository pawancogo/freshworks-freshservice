import { inject as service } from "@ember/service";
import { FORM_SCHEMA, API_LIST, PER_PAGE_RECORDS } from 'freshservice/constants/mkp-integrations/time-entry-apps/fresh-books';
import { set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import BaseComponent from '../base/component';
import { TIME_ENTRY_ACTIONS, API_METHOD_TYPES, TIMESHEET_APPS, INTEGRATABLE_TYPE } from 'freshservice/constants/mkp-integrations/time-entry-apps/common';
import { task } from 'ember-concurrency';
import translatePaths from 'freshservice/utils/translate-path-value';
import TimeUtil from "freshservice/utils/time-util";

const name = 'freshbooks';

export default class extends BaseComponent {
    @service store;
    @service('native-integration') nativeAppService;
    @service('fetch') fetch;
    @tracked formSchema;
    @service flashMessages;
    @service intl;
    timeEntryDetails = {};
    appData = {};

    constructor() {
        super(...arguments);

        /*if isEnabled is true then load field data as there is no time entry mapped for current  item */
        if (this.isEnabled) {
            this.formSchema = translatePaths(FORM_SCHEMA, this.intl);
            this.freshBookModel = this.store.createRecord('integrations/fresh-books', {
                client: null,
                project: null,
                staff: null,
                service: null
            });
            this.loadAppData();
            if (this.isChecked) {
                this.registerSelf(name, this);
            }
        }
        /*if isEnabled is false  and actionType is 'edit' then load get time entry details  for freshbooks as there is time entry mapped for current item */
        if (!this.isEnabled && this.actionType === TIME_ENTRY_ACTIONS.edit) {
            this.getTimeEntryData.perform()
        }


    }
    setFormData(fieldIdx = -1, data = []) {
        set(this.formSchema.fields[fieldIdx], 'getChoices', data)
    }

    get ticketModel() {
        return this.args.model;
    }

    get model() {
        return this.freshBookModel;
    }

    get actionType() {
        return this.args.actionType;
    }

    get moduleId() {
        return this.args.moduleId;
    }

    get timeSheetModel() {
        return this.args?.timeEntryModel ?? {};
    }

    get isEnabled() {
        return this.args.enabled;
    }

    get isChecked() {
        return this.args.checked;
    }

    async validate() {
        if (this.actionType === TIME_ENTRY_ACTIONS.edit && !this.isEnabled) return true;
        document.getElementsByClassName('fresh-books-submit')[0].click();
        return !this.model.validations.errors.length;
    }

    @(task(function* () {
        yield this.model.validate()
    })) validateForm;

    appWidgetData = async () => {
        try {
            const { widget_data = {} } = await this.nativeAppService.getIntegratedResourcesData(name, this.moduleId, this.ticketModel.id, false);
            return widget_data;
        } catch (e) {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
            return {};
        }
    }
    /*will called when checkbox state is changed */
    @action
    handleUpdate() {
        /* update task field on checked or unchecked */
        this.toggleTaskField();
        if (this.isChecked) {
            super.registerSelf(name, this);
            // if task is selected in time sheet form and isEnabled is true then perform task update in freshbooks 
            if (this.isEnabled && this.timeSheetModel?.task) {
                this.updateTaskField();
            }
        }
        else {
            super.unRegisterSelf(name);
            this.model.unloadRecord();
        }
    }

    @action
    handleInsert(...params) {
        const formInstance = params[1];
        this.formInstance = formInstance[0];
    }
    @action
    onFieldChange(freshBookModel, field, value) {
        set(freshBookModel, `${field}`, value);
        if (field === 'client') {
            this.loadProjects.perform(value);
        }
    }


    async requestPayload(timeEntry) {
        const timeEntryModel = this.timeSheetModel;
        const { "app_info": appInfo = {} } = await this.appWidgetData();
        const requestBody = {
            duration: TimeUtil.convertStringToHours(timeEntry?.timeSpent ?? timeEntry?.time_spent),
            date: timeEntryModel?.executedAt ?? new Date().toISOString(),
            'note': `${appInfo?.configs?.freshbooks_note ?? ''} ${timeEntry?.note ?? ''}`
        }
        return requestBody;
    }


    async isIntegrated(timeEntry = {}) {
        //const timeEntryModel = ttimeEntry?.id??his.timeSheetModel;
        const { "app_info": appInfo = {} } = await this.appWidgetData();
        const integratedResources = appInfo?.integrated_resources ?? [];
        const id = timeEntry?.id;
        const itemIdx = integratedResources.findIndex(({ local_integratable_id }) => local_integratable_id === parseInt(id));
        if (itemIdx < 0) {
            return -1;
        }
        else {
            return integratedResources[itemIdx].remote_integratable_id;
        }
    }

    @action
    async saveOnUpdate(timeEntry) {
        const itemFound = await this.isIntegrated(timeEntry);
        if (itemFound < 0) {
            await this.saveOnCreate(timeEntry)
        }
        else {
            try {
                const payload = await this.requestPayload(timeEntry);
                const requestPayload = {
                    method: API_METHOD_TYPES.post,
                    body: {
                        freshbooks: {
                            time_entry: {
                                ...payload,
                                billable: timeEntry.billable,
                                time_entry_id: this.timeEntryDetails?.id,
                                duration: TimeUtil.convertStringToHours(timeEntry.timeSpent),
                            }
                        }
                    }
                }
                await this.fetch.request(API_LIST.edit, requestPayload, false);
                return TIMESHEET_APPS.freshbooks.name;
            } catch (e) {
                throw TIMESHEET_APPS.freshbooks.name;
            }
        }
    }
    @action
    async saveOnCreate(timeEntry) {
        if (this.isChecked) {
            try {
                const timeEntryModel = this.timeSheetModel;
                if (this.model.isValid) {
                    const requestBody = await this.requestPayload(timeEntry);
                    if (timeEntryModel.taskId) {
                        await this.fetchService.perform();
                        if (this.model.service === '-1') {
                            await this.createService.perform();
                        }
                    }
                    const payload = {
                        "identity_id": this.model.staff,
                        "client_id": this.model.client,
                        "project_id": this.model.project,
                        "service_id": this.model.service,
                        "is_logged": true,
                        "started_at": timeEntryModel?.executedAt ?? new Date().toISOString(),
                        "timesheetId": parseInt(timeEntry.id),
                        ...requestBody,
                        'billable': timeEntry.billable
                    }
                    const requestPayload = {
                        method: API_METHOD_TYPES.post,
                        body: {
                            freshbooks: {
                                time_entry: payload
                            }
                        }
                    }
                    await this.fetch.request(API_LIST.add, requestPayload, false);
                    await this.nativeAppService.getIntegratedResourcesData(name, this.moduleId, this.ticketModel.id);
                    return TIMESHEET_APPS.freshbooks.name;
                }
            } catch (e) {
                throw TIMESHEET_APPS.freshbooks.name;
            }
        }
    }
    @(task(function* (...params) {
        try {
            let projects = [];
            const [id = '', current_page = 1, prev_records = []] = params;
            set(this.model, 'project', null);
            if (id) {
                if (this.appData[`${id}Value`]) {
                    projects = this.appData[`${id}Value`]
                }
                else {
                    projects = this.appData?.projects ?? [];
                    projects = projects.filter(({ client_id }) => client_id === parseInt(id));
                    set(this.model, 'project', null);
                    this.appData[`${id}Value`] = projects;
                }
            }
            else {
                const payload = {
                    method: API_METHOD_TYPES.get,
                };
                const { "json_data": jsonData = {} } = yield this.fetch.request(`${API_LIST.project}?per_page=${PER_PAGE_RECORDS}&page=${current_page}`, payload, false);
                const { 'projects': freshbBooksProjects = [], meta = {} } = jsonData;
                /*pagination for projects list if pages size is greater than 1 */
                projects = freshbBooksProjects;
                const { page = 0, pages = 0 } = meta;
                if (page < pages) {
                    projects.push(...prev_records)
                    this.loadProjects.perform(id, page + 1, projects);

                }
                else {
                    if (prev_records.length) {
                        projects.push(...prev_records);
                    }
                }
                projects = projects.map(({ id, ...rest }) => ({
                    id: id.toString(),
                    ...rest
                }));
                this.appData['projects'] = projects;
                this.setFormData(2, projects)
            }

        } catch (e) {
            const errorMsg = `${this.intl.t('fs.integrations.time_entry_apps.field_data_error')} ${this.intl.t('fs.integrations.time_entry_apps.project')}`
            this.flashMessages.danger(errorMsg);
        }
    }).restartable()) loadProjects;

    @task(function* () {
        try {
            const payload = {
                method: API_METHOD_TYPES.get
            }
            const { "json_data": jsonData = {} } = yield this.fetch.request(API_LIST.staff, payload, false);
            let { staff = [] } = jsonData?.response?.result?.staff ?? {};

            /* if staff is single object */
            if (!staff.length) {
                staff.push(
                    ...jsonData?.response?.business_group?.members ?? []
                )
            }
            /*pagination for staff list if pages size is greater than 1 */
            //needs back-end implementation for pagination
            // if(page<pages) {
            //     staff.push(...prev_records)
            //     this.loadClient.perform(page+1,staff);

            // }
            // else {
            //     if(prev_records.length) {
            //         staff.push(...prev_records);
            //     }
            //     staff=staff.map(({id,...rest}) =>({
            //         id:''+id,
            //         ...rest
            //     }))
            //     this.setFormData(0,staff)
            // }
            staff = staff.map(({ identity_id, last_name, first_name, ...rest }) => ({
                identity_id: identity_id.toString(),
                name: `${first_name} ${last_name}`,
                ...rest
            }));
            this.setFormData(0, staff)
        } catch (e) {
            const errorMsg = `${this.intl.t('fs.integrations.time_entry_apps.field_data_error')} ${this.intl.t('fs.integrations.time_entry_apps.staff')}`
            this.flashMessages.danger(errorMsg);
        }
    }) loadStaff;

    @(task(function* (...params) {
        try {
            const payload = {
                method: API_METHOD_TYPES.get
            }
            const [current_page = 1, prev_records = []] = params;
            const { "json_data": jsonData = {} } = yield this.fetch.request(`${API_LIST.client}?per_page=${PER_PAGE_RECORDS}&page=${current_page}`, payload, false);
            let { clients = [], pages = 0, page = 0 } = jsonData?.response?.result ?? {};
            /*pagination for client list if pages size is greater than 1 */
            //needs back-end implementation for pagination
            if (page < pages) {
                clients.push(...prev_records)
                this.loadClient.perform(page + 1, clients);

            }
            else {
                if (prev_records.length) {
                    clients.push(...prev_records);
                }
                clients = clients.map(({ id, ...rest }) => ({
                    id: '' + id,
                    ...rest
                }))
            }
            clients = clients.map(({ id, ...data }) => ({
                id: id.toString(),
                organization_firstName_lastName: data.organization
                    ? `${data.organization} (${data.fname} ${data.lname})`
                    : `${data.fname} ${data.lname}`,
                ...data
            }))
            this.setFormData(1, clients);
        } catch (e) {
            const errorMsg = `${this.intl.t('fs.integrations.time_entry_apps.field_data_error')} ${this.intl.t('fs.integrations.time_entry_apps.client')}`
            this.flashMessages.danger(errorMsg);
        }
    }).restartable()) loadClient;

    @(task(function* (...params) {
        try {
            const [projectId = '', current_page = 1, prev_records = []] = params;
            let tasks = [];
            if (projectId) {
                set(this.model, 'service', null);
                if (this.appData[`${projectId}Value`]) {
                    tasks = this.appData[`${projectId}Value`][0].services;
                    tasks = tasks.map(({ id, ...rest }) => ({
                        id: '' + id,
                        ...rest
                    }));
                }
                else {
                    let projects = this.appData?.projects ?? [];
                    projects = projects.filter(({ id }) => id === projectId);
                    if (projects.length) {
                        tasks = projects[0].services.map(({ id, ...rest }) => ({
                            id: id.toString(),
                            ...rest
                        }));
                    }
                    this.appData[`${projectId}Value`] = projects;
                }
            }
            else {
                const payload = {
                    method: API_METHOD_TYPES.get
                }
                const { "json_data": jsonData = {} } = yield this.fetch.request(`${API_LIST.service}?per_page=${PER_PAGE_RECORDS}&page=${current_page}`, payload, false);
                const { services = [], meta } = jsonData;
                tasks = services;
                const { page = 0, pages = 0 } = meta;
                /*pagination for service list if pages size is greater than 1 */
                //needs back-end implementation for pagination
                if (page < pages) {
                    tasks.push(...prev_records)
                    this.loadService.perform(projectId, page + 1, tasks);

                }
                else {
                    if (prev_records.length) {
                        tasks.push(...prev_records);
                    }
                }
                tasks = tasks.map(({ id, ...rest }) => ({
                    id: id.toString(),
                    ...rest
                }));
                this.appData['services'] = tasks;
            }
            this.setFormData(3, tasks);
        } catch (e) {
            const errorMsg = `${this.intl.t('fs.integrations.time_entry_apps.field_data_error')} ${this.intl.t('fs.integrations.time_entry_apps.task')}`
            this.flashMessages.danger(errorMsg);
        }
    }).restartable()) loadService;

    @action
    loadAppData() {
        //const default_records = 100;
        const { enabled = false } = this?.args ?? {};
        if (enabled) {
            this.formSchema.fields.forEach(async ({ name }) => {
                /* load data for freshbooks if it is not available */
                if (!this.appData[name]) {
                    switch (name) {
                        case 'project':
                            this.loadProjects.perform()
                            break;
                        case 'staff':
                            this.loadStaff.perform();
                            break;
                        case 'client':
                            this.loadClient.perform();
                            break;
                        case 'service':
                            this.loadService.perform();
                            break;
                    }
                }
            })
        }
    }

    deleteData = async () => {
        try {
            const itemId = await this.isIntegrated(this.timeSheetModel);
            if (itemId >= 0) {
                const deletePayload = {
                    method: API_METHOD_TYPES.post,

                    body: {
                        time_entry_id: itemId
                    }
                }
                await this.fetch.request(API_LIST.delete, deletePayload, false);
            }

        } catch (e) {
            this.flashMessages.danger(e.toString())
        }
    }

    /*freshbooks edit scenrio if required*/
    @(task(function* () {
        try {
            const itemId = yield this.isIntegrated(this.timeSheetModel);
            if (itemId >= 0) {
                const payload = {
                    method: API_METHOD_TYPES.post,
                    body: {
                        time_entry_id: itemId
                    }
                }
                const { 'json_data': jsonData = {} } = yield this.fetch.request(API_LIST.get, payload);
                this.timeEntryDetails = jsonData?.time_entry ?? {};
                this.registerSelf(name, this);
            }
        } catch (e) {
            const errorMsg = `${this.intl.t('fs.integrations.time_entry_apps.get_time_entry_error')} ${name}`
            this.flashMessages.danger(errorMsg);
            this.timeEntryDetails = {};
        }
    })) getTimeEntryData;

    @action
    toggleTaskField() {
        const field = this.formSchema.fields[this.formSchema.fields.length - 1];
        const hasTask = !!this.timeSheetModel.taskId;
        set(field, 'hidden', hasTask)
        set(field, 'editable', !hasTask);
        /*when task is selectd in time entry form in freshbooks task field will set as -1 by default or it will be empty if parent task in time entry form is empty */
        set(this.model, 'service', hasTask ? '-1' : '');
    }

    @(task(function* () {
        try {
            const { "app_info": appInfo = {} } = yield this.appWidgetData();
            const { status = '', integrated_resource = {} } = yield this.nativeAppService.fetchIntegratedResource(appInfo?.application?.id, this.timeSheetModel.taskId, name);
            if (status === 'error') return false;
            else {
                set(this.model, 'service', integrated_resource.remote_integratable_id);
                return true;
            }
        } catch {
            throw TIMESHEET_APPS.freshbooks.name;
        }
    })) fetchService;

    @(task(function* () {
        const { task = {} } = this.timeSheetModel;
        const taskPayload = {
            method: API_METHOD_TYPES.post,
            body: {
                name: task?.title ?? '',
                billable: this.timeSheetModel?.billable ?? false
            }
        }
        const { "app_info": appInfo = {} } = yield this.appWidgetData();
        yield this.fetch.request(API_LIST.task, taskPayload);
        yield this.loadService.perform();
        let tasks = this.appData['services'];
        tasks = tasks.filter(({ name }) => name === task?.title);
        if (tasks.length) {
            yield this.nativeAppService.createIntegratedResource(appInfo?.application?.id, tasks[0].id, this.timeSheetModel.taskId, INTEGRATABLE_TYPE);
            set(this.freshBookModel, 'service', tasks[0].id);
        }
        return;
    })) createService;
    @action
    updateTaskField() {
        this.toggleTaskField();
    }
}

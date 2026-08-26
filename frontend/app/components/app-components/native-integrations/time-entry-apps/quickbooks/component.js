
import { inject as service } from '@ember/service';
import { FORM_SCHEMA, API_LIST, BILLABLE_STATUS } from 'freshservice/constants/mkp-integrations/time-entry-apps/quick-books';
import { tracked } from '@glimmer/tracking';
import { set} from '@ember/object';
import { action } from '@ember/object';
import { TIME_ENTRY_ACTIONS, API_METHOD_TYPES, TIMESHEET_APPS, INTEGRATABLE_TYPE } from 'freshservice/constants/mkp-integrations/time-entry-apps/common';
import { task } from 'ember-concurrency';
import BaseComponent from '../base/component';
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject } from 'freshservice/utils/common';

const timeSheetAppName = 'quickbooks';
const FIELDS_TO_PREPOPULATE = ['employee', 'customer']; 
const options = {
    domain: API_LIST.host,
    use_server_password: true,
    app_name: timeSheetAppName
};
const payload = {
    method: API_METHOD_TYPES.post,
    rest_url: '',
    oauth_token: '',
    headers: {
        oauth_token: ''
    }
};
export default class extends BaseComponent {

    @service flashMessages;
    @tracked formSchema;
    @service('native-integration') nativeAppService;
    @service store;
    @service fetch;
    @service intl;
    @service moment;
    currentTimeEntryDetails = {};
    @tracked quickBooksModel = null;
    constructor() {
        super(...arguments);
        this.loadAppData.perform();
        this.formSchema = translatePaths(deepCloneNestedObject(FORM_SCHEMA), this.intl);
        this.quickBooksModel = this.store.createRecord('integrations/quick-books');
        if (this.actionType === TIME_ENTRY_ACTIONS.edit) {
            this.getQuickBooksDetails.perform()
        }

    }

    get actionType() {
        return this.args.actionType;
    }

    get isChecked() {
        return this.args.checked;
    }

    get moduleId() {
        return this.args.moduleId;
    }

    get ticketModel() {
        return this.args.model;
    }

    get model() {
        return this.quickBooksModel;
    }

    get timeEntryModel() {
        return this.args.timeEntryModel
    }
    @action
    onFieldChange(model, field, value) {
        set(model, field, value);
    }

    appWidgetData = async () => {
        try {
            const { widget_data = {} } = await this.nativeAppService.getIntegratedResourcesData(timeSheetAppName, this.moduleId, this.ticketModel.id, false);
            return widget_data;
        } catch (e) {
            this.flashMessages.danger(e.toString());
            return {};
        }
    }

    validate = async () => {
        document.getElementsByClassName('quick-books-submit')[0].click();
        return !this.model.validations.errors.length;
    }

    @(task(function* () {
        yield this.model.validate();
    })) validateForm;

    @(task(function* () {
        const { 'app_info': appInfo = {}, 'item_info': itemInfo = {} } = yield this.appWidgetData();   
        const { 'access_token': accessToken = '' } = yield this.authToken;
        yield this.formSchema.fields.forEach(async (field, i) => {
            const company_id = appInfo?.configs?.company_id ?? -1;
            if (field.name === 'description') {
                return;
            }

            const totalCount = await this.getFieldCount(field.name, accessToken, company_id);
            const maxLimit = API_LIST.paginationMaxLimit;
            const totalPageCount = Math.ceil(totalCount / maxLimit);

            for (let pageIndex = 1; pageIndex <= totalPageCount; pageIndex++) {
                try {
                    const pagination = API_LIST.paginationQuery(((pageIndex - 1) * maxLimit + 1), maxLimit);
                    const query = `${API_LIST[field.name]} ${pagination}`;

                    payload.rest_url = API_LIST.query(company_id, query);
                    payload.oauth_token = accessToken;
                    payload.method = API_METHOD_TYPES.get;
                    if (payload.body) {
                        delete payload.body;
                    }
                    const { text = '' } = await this.nativeAppService.proxyRequest(options, payload);
                    let res = JSON.parse(text);
                    if(field.name === 'service') {
                        if (res?.QueryResponse?.Item) {
                            res.QueryResponse.Item.map((service)=> {
                                if (service.Name !== service.FullyQualifiedName) { //ex: (Name = "Goods" FullyQualifiedName = "Goods:ashgoods1" show all the ancestors service by /)
                                    let nameLength = service.Name.length + 1
                                    let value = service.FullyQualifiedName.replace(/:/g, '/');
                                    value = value.slice(0, -nameLength);
                                    service['subFolderPath'] = value;  
                                }
                            })
                        }
                    }
                    const fieldName = field.name === 'service' ? 'Item' : field.name.charAt(0).toUpperCase() + field.name.slice(1);
                    res = res?.QueryResponse?.[`${fieldName}`] ?? [];
                    let choices = this.formSchema.fields[i].getChoices
                    choices = [...(choices ?? []), ...res];
                    if (choices.length && (FIELDS_TO_PREPOPULATE.includes(field.name))) {
                        let email = field.name === 'employee' ? itemInfo.responder?.email : (field.name === 'customer' ? itemInfo.requester?.email : null);
                        let selectedField = [];
                        if(email) {
                            selectedField = choices.flat().filter(item => item.PrimaryEmailAddr && item.PrimaryEmailAddr.Address === email);
                        }
                        if (!selectedField.length && field.name === 'customer') {
                            selectedField = choices.flat().filter(item => item.DisplayName === itemInfo.requester?.name);
                        }
                        if(selectedField.length) {
                            set(this.model, field.name, selectedField[0].Id);
                        }
                    }
                    set(this.formSchema.fields[i], 'getChoices', choices);

                    if (choices.length === totalCount) {
                        set(this.formSchema.fields[i], 'editable', true);
                    }
                }
                catch (e) {
                    const err = `${this.intl.t('fs.integrations.time_entry_apps.field_data_error')} ${field.name}`
                    this.flashMessages.danger(err);
                    set(this.formSchema.fields[i], 'getChoices', []);
                    set(this.formSchema.fields[i], 'editable', true);
                    break;
                }
            }
        })
        if (this.isChecked) {
            this.registerSelf(timeSheetAppName, this);
        }

        if (!this.quickBooksModel.description) {
            this.quickBooksModel.description = appInfo?.configs?.quickbooks_note;
        }
    })) loadAppData;

    async getFieldCount(fieldName, accessToken, company_id) {
        payload.rest_url = API_LIST.query(company_id, API_LIST[fieldName+'Count'])
        payload.oauth_token = accessToken;
        payload.method = API_METHOD_TYPES.get;
        if (payload.body) {
            delete payload.body;
        }
        const { text = '' } = await this.nativeAppService.proxyRequest(options, payload);
        if (text) {
            let resp = JSON.parse(text);
            return resp?.QueryResponse?.totalCount ?? 0;
        }
        return 0;
    }

    get authToken() {
        const host = window.location.origin;
        const res = this.fetch.request(`${host}/${API_LIST.access_token}`, { method: API_METHOD_TYPES.get }, true).then((res) => res.json());
        return res;
    }


    async buildPayload(timeEntry) {
        const timeSpent = timeEntry?.timeSpent ?? timeEntry?.time_spent;
        const { model } = this;
        const bodyJson = {
            "TxnDate": this.moment.moment(this.timeEntryModel.executedAt).format('YYYY/MM/DD'),
            "NameOf": "Employee",
            "Description": `${model.description}`,
            "ItemRef": {
                "value": model.service
            },
            "Minutes": timeSpent.split(':')[1],
            "Hours": timeSpent.split(':')[0],
            "BillableStatus": BILLABLE_STATUS[timeEntry.billable],
            "sparse": false,
            "HourlyRate": this.getServiceUnitPrice(),
            "Taxable": timeEntry.billable,
            "EmployeeRef": {
                "value": model.employee
            },
            "SyncToken": model?.SyncToken ?? 0,
            "CustomerRef": {
                "value": model.customer
            }
        };
        return bodyJson;
    }

    @action
    handleUpdate() {
        if (this.isChecked) {
            this.registerSelf(timeSheetAppName, this);
        }
        else {
            this.unRegisterSelf(timeSheetAppName);
            this.model.unloadRecord()
        }
    }

    getServiceUnitPrice() {
        const serviceField = this.formSchema.fields.find(({ name }) => name === 'service');
        if(serviceField) {
            const serviceObj = serviceField.getChoices.find(({ Id }) => Id === this.model.service)
            return serviceObj?.UnitPrice || 0;
        }

        return 0;
    }

    @action
    async saveOnUpdate(timeEntry) {
        try {
            if (this.isChecked) {
                const { 'app_info': appInfo = {} } = await this.appWidgetData();
                const data = appInfo?.integrated_resources ?? [];
                const itemId = this.getItemId(data, timeEntry);
                /* if  quickbookModel id is then there already exisiting quickbooks item is linked with current time entry item then need make update all for quickbooks  */
                if (itemId >= 0) {
                    const company_id = appInfo?.configs?.company_id ?? -1;
                    const { 'access_token': accessToken = '' } = await this.authToken;
                    const bodyJson = await this.buildPayload(timeEntry);
                    bodyJson.Id = data[itemId].remote_integratable_id;
                    payload.headers.oauth_token = accessToken
                    payload.rest_url = `${API_LIST.add_time_entry(company_id)}`;
                    payload.method = API_METHOD_TYPES.post;
                    payload.body = JSON.stringify(bodyJson);
                    await this.nativeAppService.proxyRequest(options, payload);
                    return TIMESHEET_APPS.quickbooks.name;
                }
                /* if enabled is false  then current time sheet has not linked with quickbooks it should create new entry in quickbooks*/
                else {
                    return await this.saveOnCreate(timeEntry)
                }
            }
        } catch (e) {
            throw TIMESHEET_APPS.quickbooks.name;
        }
    }
    @action
    async saveOnCreate(timeEntryDetails = null) {
        try {
            /* only if current checkox is checked then only make api call */
            if (this.isChecked) {
                const { 'app_info': appInfo = {} } = await this.appWidgetData();
                const { access_token = '' } = await this.authToken;
                //applicationId, remoteId, localId, integratableType
                const companyId = appInfo?.configs?.company_id ?? -1;
                const bodyJson = await this.buildPayload(timeEntryDetails);
                payload.oauth_token = access_token
                payload.rest_url = API_LIST.add_time_entry(companyId);
                payload.method = API_METHOD_TYPES.post;
                payload.body = JSON.stringify(bodyJson);
                const { text = '' } = await this.nativeAppService.proxyRequest(options, payload);
                const res = JSON.parse(text);
                const quickBookResponse = res?.TimeActivity ?? null;
                /*if quickbooks response is returned then map quickbooks item with local time sheet id  */
                if (quickBookResponse) {
                    const { Id = '' } = quickBookResponse;
                    const appId = appInfo?.application?.id ?? -1;
                    if (appId >= 0) {
                        await this.nativeAppService.createIntegratedResource(appId, parseInt(Id), parseInt(timeEntryDetails.id), INTEGRATABLE_TYPE);
                        await this.nativeAppService.getIntegratedResourcesData(timeSheetAppName, this.moduleId, this.ticketModel.id);
                        return TIMESHEET_APPS.quickbooks.name;
                    }
                }

            }
        } catch (e) {
            throw TIMESHEET_APPS.quickbooks.name;
        }
    }
    @(task(function* () {
        try {
            const id = this?.args?.timeEntryModel?.id ?? -1;
            const { 'app_info': appInfo = {} } = yield this.appWidgetData();
            const integratedResources = appInfo?.integrated_resources ?? [];
            const appId = appInfo?.configs?.company_id ?? -1;
            const itemIdx = integratedResources.findIndex(({ local_integratable_id = -1 }) => local_integratable_id === parseInt(id));
            const { 'access_token': accessToken } = yield this.authToken;
            payload.oauth_token = accessToken;
            payload.method = API_METHOD_TYPES.get;
            if (itemIdx >= 0) {
                payload.rest_url = `${API_LIST.add_time_entry(appId)}/${integratedResources[itemIdx]?.remote_integratable_id}`;
                const { text = '' } = yield this.nativeAppService.proxyRequest(options, payload);
                const timeActivity = JSON.parse(text)?.TimeActivity ?? null;
                if (timeActivity) {
                    const currentRecord = this.store.peekRecord('integrations/quick-books', timeActivity.Id);
                    if (!currentRecord) {
                        this.quickBooksModel = this.store.createRecord('integrations/quick-books', {
                            ...timeActivity,
                            id: timeActivity.Id,
                            customer: timeActivity.CustomerRef.value,
                            employee: timeActivity.EmployeeRef.value,
                            service: timeActivity.ItemRef.value,
                            description: timeActivity.Description,
                        })
                    }
                    else {
                        this.quickBooksModel = currentRecord;
                        this.quickBooksModel.SyncToken = timeActivity.SyncToken;
                    }
                }
                this.registerSelf(timeSheetAppName, this);
            }
        } catch (e) {
            const err = `${this.intl.t('fs.integrations.time_entry_apps.get_time_entry_error')} ${timeSheetAppName}`
            this.flashMessages.danger(err);
        }
    })) getQuickBooksDetails;

}

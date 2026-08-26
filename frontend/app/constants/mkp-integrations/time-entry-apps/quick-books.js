const API_LIST = {
    customer: 'select * from customer',
    employee: 'select id, displayname, PrimaryEmailAddr from employee',
    service: "select * from Item where type ='service'",
    customerCount: 'select count(*) from customer',
    employeeCount: 'select count(*) from employee',
    serviceCount: `select count(*) from Item where type ='service'`,
    paginationQuery: (start, maxLimit) => `startposition ${start} maxresults ${maxLimit}`,
    paginationMaxLimit: 1000, // max limit in quickbook
    query: (company_id = -1, query = '') => `v3/company/${company_id}/query?query=${query}`,
    host: 'https://quickbooks.api.intuit.com',
    access_token: 'integrations/refresh_access_token/quickbooks',
    add_time_entry: (company_id = -1) => `v3/company/${company_id}/timeactivity`
};

const FORM_SCHEMA = {
    name: 'quickbooks',
    formOptions: { class: 'quickbooks-form-container' },
    fields: [{
        name: 'employee',
        label: 'fs.integrations.time_entry_apps.quickbooks.labels.employee',
        placeholder: 'fs.integrations.time_entry_apps.quickbooks.employee',
        inputType: 'power-select-field',
        editable: false,
        required: true,
        renderInPlace: true,
        optionValuePath: 'Id',
        optionLabelPath: 'DisplayName',
        autocomplete: "off",
        getChoices: []
    },
    {
        name: 'customer',
        label: 'fs.integrations.time_entry_apps.quickbooks.labels.customer',
        placeholder: 'fs.integrations.time_entry_apps.quickbooks.customer',
        inputType: 'power-select-field',
        editable: false,
        required: true,
        renderInPlace: true,
        optionValuePath: 'Id',
        optionLabelPath: 'DisplayName',
        autocomplete: "off",
        loading: true,
        loadingMessage: 'test',
        getChoices: []
    }, {
        name: 'service',
        label: 'fs.integrations.time_entry_apps.quickbooks.labels.service',
        placeholder: 'fs.integrations.time_entry_apps.quickbooks.service',
        inputType: 'power-select-field',
        editable: false,
        required: true,
        renderInPlace: true,
        optionValuePath: 'Id',
        fieldOptions: {
            optionsComponent: 'ui-components/dropdown/options-component/quick-books'
        },
        optionLabelPath: 'Name',
        autocomplete: "off",
        getChoices: []
    }, {
        name: 'description',
        label: 'fs.integrations.time_entry_apps.quickbooks.labels.description',
        placeholder: 'fs.integrations.time_entry_apps.quickbooks.description',
        inputType: 'textarea-field',
        renderInPlace: true,
        editable: true,
        required: true

    }]
};

/* Billable states for quickbooks while generating payload */
const BILLABLE_STATUS = {
    true: 'Billable',
    false: 'NotBillable'
}
export {
    FORM_SCHEMA,
    API_LIST,
    BILLABLE_STATUS
}

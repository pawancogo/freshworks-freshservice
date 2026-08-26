const API_LIST = {
    add: 'api_integrations/freshbooks_api/create_time_entry',
    get: 'api_integrations/freshbooks_api/fetch_time_entry',
    delete: 'api_integrations/freshbooks_api/delete_time_entry',
    edit: 'api_integrations/freshbooks_api/update_time_entry',
    service: 'api_integrations/freshbooks_api/fetch_tasks',
    project: 'api_integrations/freshbooks_api/fetch_projects',
    client: 'api_integrations/freshbooks_api/fetch_clients',
    staff: 'api_integrations/freshbooks_api/fetch_staff',
    task:'api_integrations/freshbooks_api/create_task'
};

const PER_PAGE_RECORDS = 100;
const FORM_SCHEMA = {
    name: 'FreshBooks',
    formOptions: { class: 'freshbooks-add-form' },
    fields: [{
        name: 'staff',
        label: 'fs.integrations.time_entry_apps.staff',
        placeholder: 'fs.integrations.time_entry_apps.staff_placeholder',
        inputType: 'power-select-field',
        editable: true,
        required: true,
        renderInPlace: true,
        optionValuePath: 'identity_id',
        optionLabelPath: 'name',
        autocomplete: "off",
        class: 'test-world',
        id: 'test'
    },
    {
        name: 'client',
        label: 'fs.integrations.time_entry_apps.client',
        placeholder: 'fs.integrations.time_entry_apps.client_placeholder',
        inputType: 'power-select-field',
        editable: true,
        required: true,
        renderInPlace: true,
        optionValuePath: 'id',
        optionLabelPath: 'organization_firstName_lastName',
        autocomplete: "off",
        loading: true,
        loadingMessage: 'test'
    }, {
        name: 'project',
        label: 'fs.integrations.time_entry_apps.project',
        placeholder: 'fs.integrations.time_entry_apps.freshbooks.project_placeholder',
        inputType: 'power-select-field',
        editable: true,
        required: true,
        renderInPlace: true,
        optionValuePath: 'id',
        optionLabelPath: 'title',
        autocomplete: "off"
    }, {
        name: 'service',
        label: 'fs.integrations.time_entry_apps.task',
        placeholder: 'fs.integrations.time_entry_apps.task_placeholder',
        inputType: 'power-select-field',
        editable: true,
        required: true,
        renderInPlace: true,
        optionValuePath: 'id',
        optionLabelPath: 'name',
        autocomplete: "off",
        disabled: true

    }
    ]
};

export {
    API_LIST,
    FORM_SCHEMA,
    PER_PAGE_RECORDS
}
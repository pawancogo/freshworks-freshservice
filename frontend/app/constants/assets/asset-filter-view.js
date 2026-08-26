import { DATE_CHOICES } from '../module-view';

const FILTER_FIELD_MAP = {
    workspace: 'workspace_id',
    group_id: 'group',
    agent_id: 'agent',
    user_id: 'requester',
    asset_type_id: 'asset_type',
    location_id: 'location'
};

const FIELD_TYPE_MAP = {
    // field name
    workspace_id: 'default_workspace',
    agent: 'default_agent',
    department_id: 'default_department',
    group: 'default_group',
    requester: 'default_requester',
    asset_type: 'default_asset_type',
    location: 'custom_dropdown',

    // field type
    nested_field: 'nested_field',
    dropdown: 'custom_dropdown',
    date_only: 'custom_date',
    date: 'custom_date',
    number: 'custom_number_filter_field',
    bigint: 'custom_number_filter_field',
    lookup: 'custom_lookup'
};

const FILTER_FORM_TYPE = 'assetListFilter';

const NUMBER_FIELD_TYPE = ['number', 'bigint'];

const NUMBER_FILTER_FIELD_CONFIG = {
    inputType: 'render-component',
    position: null,
    fieldOptions: {
        componentPath: 'components/ui-components/empty-yield'
    },
    fieldClasses: 'number-filter-field',
    fields: [{
        fieldType: 'power-select-field',
        choices: [
            { id: 0, value: 'is', label: 'fs.applications.detail.user.filter.numeric_filter.equal' },
            { id: 1, value: 'is_greater_than', label: 'fs.applications.detail.user.filter.numeric_filter.greater_than' },
            { id: 2, value: 'is_greater_than_or_equal', label: 'fs.applications.detail.user.filter.numeric_filter.greater_than_or_eql' },
            { id: 3, value: 'is_less_than', label: 'fs.applications.detail.user.filter.numeric_filter.less_than' },
            { id: 4, value: 'is_less_than_or_equal', label: 'fs.applications.detail.user.filter.numeric_filter.less_than_or_eql' }
        ]
    }, {
        fieldType: 'number-field'
    }]
};

const QUERY_API_FIELD_MAP = {
    asset_type: 'ci_type_id',
    requester: 'user_id',
    location: 'location_id',
    group: 'group_id',
    agent: 'agent_id',
    discovery_enabled: 'is_discovery_enabled'
}

const DEFAULT_FILTER_FIELDS = [{
    id: 'created_at',
    name: 'created_at',
    label: 'fs.common.created',
    field_type: 'custom_date',
    default_field: true,
    choices: DATE_CHOICES
}, {
    id: 'updated_at',
    name: 'updated_at',
    label: 'fs.common.updated',
    field_type: 'custom_date',
    default_field: true,
    choices: DATE_CHOICES
}, {
    id: 'author_type',
    name: 'author_type',
    label: 'fs.common.created_by',
    field_type: 'custom_dropdown',
    default_field: true,
    choices: [
        { id: 1, value: 'Cmdb::AwsDiscovery', label: 'fs.assets.aws_discovery' }, 
        { id: 2, value: 'Cmdb::AzureDiscovery', label: 'fs.assets.azure_discovery' },
        { id: 3, value: 'Integrations::GoogleAccount', label: 'fs.assets.chrome_connector' },
        { id: 4, value: 'Device 42', label: 'fs.assets.device_42' },
        { id: 5, value: 'Itil::ScanAgent', label: 'fs.assets.discovery_agent' },
        { id: 6, value: 'Itil::Probe', label: 'fs.assets.discovery_probe' },
        { id: 7, value: 'Integrations::JamfConnector', label: 'fs.assets.jamf_connector' },
        { id: 8, value: 'User', label: 'fs.assets.user' },
        { id: 9, value: 'Cmdb::VMwareVCenterDiscovery', label: 'fs.assets.vmware_vcenter' }
    ]
}, {
    id: 'discovery_enabled',
    name: 'discovery_enabled',
    label: 'fs.assets.list.discovery_enabled',
    field_type: 'custom_dropdown_single',
    default_field: true,
    choices: [{
        id: 'enabled',
        value: 'true',
        label: 'fs.common.enabled' 
    }, {
        id: 'disabled',
        value: 'false',
        label: 'fs.common.disabled'
    }]
}];

const FILTER_FIELD_ORDER = [
    'workspace_id', 'asset_type', 'requester', 'department_id', 'location', 'agent', 'group', 
    'created_at', 'updated_at', 'impact', 'author_type', 'end_of_life', 'discovery_enabled'
];

const FIILTER_NONE_OPTION_FIELD_TYPES = ['default_department', 'default_agent', 'default_group', 'custom_date', 'custom_dropdown'];

const isCustomLookupField = (field) => {
    return field.field_type === 'lookup' && !field.default_field;
};

export {
    FIELD_TYPE_MAP,
    DEFAULT_FILTER_FIELDS,
    QUERY_API_FIELD_MAP,
    FILTER_FIELD_MAP,
    NUMBER_FIELD_TYPE,
    FILTER_FORM_TYPE,
    FIILTER_NONE_OPTION_FIELD_TYPES,
    NUMBER_FILTER_FIELD_CONFIG,
    FILTER_FIELD_ORDER,
    isCustomLookupField
}
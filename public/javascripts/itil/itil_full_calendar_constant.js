//Change calendar constant
var CHANGE_DEFAULT_FIELDS_CHOICES = {
    created_at: {
      choices: [
        { id: 'any_time', value: I18n.t('js_translations.change_calendar_filter.any_time')},
        { id: '5', value: I18n.t('js_translations.change_calendar_filter.five_minutes')},
        { id: '15', value: I18n.t('js_translations.change_calendar_filter.fifteen_minutes')},
        { id: '30', value: I18n.t('js_translations.change_calendar_filter.thirty_minutes')},
        { id: '60', value: I18n.t('js_translations.change_calendar_filter.one_hour')},
        { id: '240', value: I18n.t('js_translations.change_calendar_filter.four_hours')},
        { id: '720', value: I18n.t('js_translations.change_calendar_filter.twelve_hours')},
        { id: '1440', value: I18n.t('js_translations.change_calendar_filter.twentyfour_hours')},
        { id: 'today', value: I18n.t('js_translations.change_calendar_filter.today')},
        { id: 'yesterday', value: I18n.t('js_translations.change_calendar_filter.yesterday')},
        { id: 'week', value: I18n.t('js_translations.change_calendar_filter.seven_days')},
        { id: 'month', value: I18n.t('js_translations.change_calendar_filter.thirty_days')},
        { id: 'two_months', value: I18n.t('js_translations.change_calendar_filter.two_months')},
        { id: 'six_months', value: I18n.t('js_translations.change_calendar_filter.six_months')},
        { id: 'set_date', value: I18n.t('js_translations.change_calendar_filter.set_date') , dependentIds: { field: ['date_range'] } }
      ]
    },
    'custom_date': {
      choices: [
        { id: 'today', value: I18n.t('js_translations.change_calendar_filter.today')},
        { id: 'week', value: I18n.t('js_translations.change_calendar_filter.seven_days')},
        { id: 'month', value: I18n.t('js_translations.change_calendar_filter.thirty_days')},
        { id: 'two_months', value: I18n.t('js_translations.change_calendar_filter.two_months')},
        { id: 'six_months', value: I18n.t('js_translations.change_calendar_filter.six_months')},
        { id: 'set_date', value: I18n.t('js_translations.change_calendar_filter.set_date'), dependentIds: { field: ['date_range'] }}
      ]
    },
    'agent': {
      choices: [
        { id: 0, value: I18n.t('js_translations.change_calendar_filter.me')},
        { id: -1, value: I18n.t('js_translations.change_calendar_filter.unassigned')}
      ]
    },
    'group': {
      choices: [
        { id: 0, value: I18n.t('js_translations.change_calendar_filter.mygroups')},
        { id: -1, value: I18n.t('js_translations.change_calendar_filter.unassigned')}
      ]
    },
    'approval_status': {
        choices: [
            { id: 0, value: I18n.t('js_translations.change_calendar_filter.requested')},
            { id: 1, value: I18n.t('js_translations.change_calendar_filter.approved')},
            { id: 2, value: I18n.t('js_translations.change_calendar_filter.rejected')},
            { id: 3, value: I18n.t('js_translations.change_calendar_filter.cancelled')},
            { id: 4, value: I18n.t('js_translations.change_calendar_filter.not_requested')}
        ]
    }
}

var CHANGE_FIELD_DOM_TYPE_MAPPING = {
    default_requester: 'autocomplete_select',
    default_change_type: 'multi_select',
    default_status: 'multi_select',
    default_priority: 'multi_select',
    default_impact: 'multi_select',
    default_risk: 'multi_select',
    default_group: 'multi_select',
    default_agent: 'multi_select',
    default_approval_status: 'multi_select',
    default_created_at: 'single_select',
    default_department: 'multi_select',
    default_category: 'multi_select',
    default_category: 'nested_field',
    nested_field: 'nested_field',
    custom_dropdown: 'multi_select',
    custom_date: 'single_select',
    custom_lookup: 'lookup'
}
var FIELD_NAME_ALIAS = {
    group: 'group_id',
    agent: 'owner_id',
    requester: 'requester_id',
    department: 'department_id',
    change_window: 'change_window_id',
}
var MAX_SELECTION_SIZE = 100;
var AUTOCOMPLETE_DEFAULTS = { 
    requester: {
        url: "/search/autocomplete/requesters",
        container: "requester",
        max_limit: 3
    },
    department: {
        url: "/search/autocomplete/departments",
        container: "department",
        max_limit: MAX_SELECTION_SIZE
    },
    application:{
        url: '/api/_/applications',
        container: 'software',
        max_limit: MAX_SELECTION_SIZE
    }
};

var CHANGE_CONDITION_HASH_FOR_DEFAULT_FIELDS = {
    responder_id: {
        condition: 'responder_id',
        operator: 'is_in',
        type: 'default',
    },
    requester_id: {
        condition: 'requester_id',
        operator: 'is_in',
        type: 'default',
    },
    department_id: {
        condition: 'department_id',
        operator: 'is_in',
        type: 'default',
    },
    group_id: {
        condition: 'group_id',
        operator: 'is_in',
        type: 'default',
    },
    // not present in fields json
    approval_status: {
        condition: 'approval_status',
        operator: 'is_in',
        type: 'default',
    },
    // not present in fields json
    created_at: {
        condition: 'created_at',
        operator: 'is_greater_than',
        type: 'default',
    },
    status: {
        condition: 'status',
        operator: 'is_in',
        type: 'default',
    },
    category: {
        condition: 'category',
        operator: 'is',
        type: 'default',
    },
    sub_category: {
        condition: 'sub_category',
        operator: 'is',
        type: 'default',
    },
    item_category: {
        condition: 'item_category',
        operator: 'is',
        type: 'default',
    },
    priority: {
        condition: 'priority',
        operator: 'is_in',
        type: 'default',
    },
    urgency: {
        condition: 'urgency',
        operator: 'is_in',
        type: 'default',
    },
    impact: {
        condition: 'impact',
        operator: 'is_in',
        type: 'default',
    },
    risk: {
        condition: 'impact',
        operator: 'is_in',
        type: 'default',
    },
    change_type: {
        condition: 'change_type',
        operator: 'is_in',
        type: 'default',
    },
    planned_start_date: {
        condition: 'planned_start_date',
        operator: 'is_greater_than',
        type: 'default',
    },
    planned_end_date: {
        condition: 'planned_end_date',
        operator: 'is_greater_than',
        type: 'default',
    },
    change_window_id: {
        condition: 'change_window_id',
        operator: 'is_in',
        type: 'default',
    },
};
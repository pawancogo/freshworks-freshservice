var OLA_CONSTANTS =  {
    defaultEmailToChoices : [{
        id: '0',
        name: I18n.t('js_translations.ola_policy.assigned_agent'),
        type: 'agent'
    }, {
        id: -1,
        name: I18n.t('js_translations.employee_onboarding.base_actors.reporting_manager'),
        type: 'agent'
    },{
        id: -2,
        name: "js_translations.ola_policy.agent_assigned_in_parent_entity",
        type: 'agent'
    },{
        id: -3,
        name: "js_translations.ola_policy.reporting_manager_of_agent_assigned_in_parent_entity",
        type: 'agent'
    }],
    timeUnits : {
        1: 60,
        2: 3600,
        3: 86400,
        4: 2592000
    },
    resolutionUnit : [{
        "unit": I18n.t("js_translations.ola_policy.minutes"),
        "value": 60
    },
    {
        "unit": I18n.t("js_translations.ola_policy.hours"),
        "value": 3600
    },
    {
        "unit": I18n.t("js_translations.ola_policy.days"),
        "value": 86400
    },
    {
        "unit": I18n.t("js_translations.ola_policy.months"),
        "value": 2592000
    }
    ],
    escalationUnit : [{
        "unit": I18n.t("js_translations.ola_policy.before_oneweek"),
        "value": -605700
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_threeday"),
        "value": -260100
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_twoday"),
        "value": -173700
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_day"),
        "value": -87300
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_twelve"),
        "value": -44100
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_eight"),
        "value": -29700
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_four"),
        "value": -15300
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_two"),
        "value": -8100
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_one"),
        "value": -4500
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_half"),
        "value": -2700
    },
    {
        "unit": I18n.t("js_translations.ola_policy.immediately"),
        "value": 0
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_half"),
        "value": 1800
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_one"),
        "value": 3600
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_two"),
        "value": 7200
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_four"),
        "value": 14400
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_eight"),
        "value": 28800
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_twelve"),
        "value": 43200
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_day"),
        "value": 86400
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_twoday"),
        "value": 172800
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_threeday"),
        "value": 259200
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_oneweek"),
        "value": 604800
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_twoweek"),
        "value": 1209600
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_onemonth"),
        "value": 2592000
    }
    ],
    businessHours : [{
        "value": true,
        "type": I18n.t("js_translations.ola_policy.business_time")
    }, {
        "value": false,
        "type": I18n.t("js_translations.ola_policy.calendar_time")
    }],
    inverseTimeUnits : {
        60: 1,
        3600: 2,
        86400: 3,
        2592000: 4
    },
    resolveOptions : {
        '2592000': 12,
        '86400': 365,
        '3600': 8760,
        '60': 525600
    },
    conditionFilter: {
        'ignore_field_types': ['subject'],
        'no_value_ops_list': ['is_empty', 'is_not_empty', 'is_any_value'],
        'add_new_label': I18n.t('js_translations.business_rules.add_condition'),
        'ops_list': {
            'text': ["is", "is_not", "contains", "does_not_contain", "starts_with", "ends_with", "is_empty", "is_not_empty"],
            'paragraph': ["is", "is_not", "contains", "does_not_contain", "starts_with", "ends_with"],
            'choicelist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty'],
            'nestedlist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty', 'is_any_value'],
            'numeric': ["is", "is_not", "greater_than", "less_than", "greater_than_or_eql", "less_than_or_eql", "is_empty", "is_not_empty"],
            'date': ["is_in_the_range"],
            'checkbox': ['is'],
            'multiselect_choicelist': ['includes', 'does_not_include', 'is_empty', 'is_not_empty'],
            'custom_operator_list': ['includes'],
            'ws_operator_list': ['includes', 'does_not_include']
        },
        'search_urls': {
            'owner_id' : '/search/autocomplete/agents?q=',
            'requested_parent_catalog_item': '/search/autocomplete/catalog_items?q=',
            'department_id': '/search/autocomplete/departments?q=',
            'requested_parent_catalog_category': '/search/autocomplete/catalog_item_categories?q=',
            'group_id': '/search/autocomplete/agent_groups?q=',
            'responder_id': '/search/autocomplete/itil_agents?q='
        }
    },
    action : {
        'new': I18n.t('js_translations.save'),
        'edit' : I18n.t('js_translations.update')
    }
}
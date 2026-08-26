
var AGENT_SHOW_CONSTANTS = {
    'role_scopes_available': ["0", "1", "2", "3"],
    'role_scopes': {
        0: "entire_helpdesk",
        1: "member_groups",
        2: "specified_groups",
        3: "assigned_items"
    },
    'no_value_ids': ['0', '1', '3'],
    'roles_help_text': {
        'default': I18n.t('js_translations.filter_component.placeholders.default'),
        'add_condition': I18n.t('js_translations.filter_component.placeholders.add_role'),
        'not_found': I18n.t('js_translations.filter_component.placeholders.not_found'),
        'incomplete_field': I18n.t('js_translations.filter_component.placeholders.incomplete_field'),
        'invalid_filter': I18n.t('js_translations.filter_component.placeholders.invalid_filter'),
    },
    'api_endpoints': {
        'map_groups_roles_ws': '/map_workspace_groups_and_roles',
        'unmap_ws': '/unmap_workspace',
        'fetch_groups_roles_ws': '/get_user_roles_with_scope_of_workspace',
        'get_list_of_elevated_permissions': '/get_list_of_elevated_and_blocked_permission'
    },
    asset_path: {
        'no-workspace': '/assets/workspace/no-workspace.svg'
    },
};

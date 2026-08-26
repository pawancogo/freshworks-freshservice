const DEFAULT_TAB = [
    { "name" : "details" },
    { "name" : "locations" },
    { "name" : "contacts" },
    { "name" : "departments" }
]

const CLIENT_DETAILS_TABS = [
    ['details',         'module-clients/details/details-tab-content'],
    ['locations',       'module-clients/details/locations'],
    ['contacts',        'module-clients/details/contacts'],
    ['departments',     'module-clients/details/departments'],
    ['empty',           null]
];

const CLIENT_DETAILS_TAB_COMPONENTS = CLIENT_DETAILS_TABS.reduce((acc, arr) => {
    acc[arr[0]] = arr[1];
    return acc;
}, {});

const RESPONSIVE_TAB_NAV_CONFIG = {
    tab_text_font: '600 14px -apple-system, BlinkMacSystemFont, "Segoe UI", "Roboto", "Helvetica Neue", Arial, sans-serif',
    tab_pill_font: '400 12px -apple-system, BlinkMacSystemFont, "Segoe UI", "Roboto", "Helvetica Neue", Arial, sans-serif',
    offset: 18,
    tab_padding_width: 32,
    tab_pill_width: 24,
    more_tab_width: 84
}

const CLIENT_RELATED_MODULES = {
    location: 'location',
    department: 'department',
    contact: 'contact'
};

const RESET_LIST_PAGE_URL_PARAMS = {
    order_by: null,
    order_type: null,
    page: null,
    per_page: null,
    selected_item: null,
    state: null
}

const AUTO_COMPLETE_FIELDS = ['head_name', 'prime_user_name'];

const PRIVILEGES_TABS_MAP = (clientsService) => {
    return {
        details: true,
        locations: clientsService.canViewLocations,
        contacts: clientsService.canViewContacts,
        departments: clientsService.canViewDepartment
    }
  }

export {
    DEFAULT_TAB,
    CLIENT_DETAILS_TABS,
    RESPONSIVE_TAB_NAV_CONFIG,
    CLIENT_DETAILS_TAB_COMPONENTS,
    CLIENT_RELATED_MODULES,
    RESET_LIST_PAGE_URL_PARAMS,
    AUTO_COMPLETE_FIELDS,
    PRIVILEGES_TABS_MAP
}

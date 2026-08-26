var GUEST_ITILDESK_API_PREFIX = '/support/guests/employee_journeys/';
var GUEST_JOURNEY_SERVICE_API_PREFIX = '/support/v1/guests/journeys/';
var JOURNEY_SERVICE_API_PREFIX = '/support/v1/journeys/';

var API_URLS = {
  ticket : {
    list            : '/support/v2/tickets',
    show            : '/support/v2/tickets',
    new             : '/support/v2/tickets/new',
    verifyEmail     : '/support/tickets/check_email',
    requesterSearch : '/search/autocomplete/all_users',
    ccSearch        : '/support/tickets/search_cc_emails',
    configureExport : '/support/tickets/configure_export',
    exportTicket    : '/support/tickets/export_csv?filter_name=',
    portalUserSearch: '/support/tickets/portal_user_search'
  },
  post_incident_report : {
    list            : '/support/v2/post_incident_reports',
    show            : '/support/v2/post_incident_reports/[report_id]'
  },
  journey_requests  : {
    list              : JOURNEY_SERVICE_API_PREFIX + 'requests',
    getActivityDetails: JOURNEY_SERVICE_API_PREFIX + 'requests/[request_id]/activities/[activity_id]',
    getGuestActivityDetails: GUEST_JOURNEY_SERVICE_API_PREFIX + 'requests/[request_id]/activities/[activity_id]',
    getInitiatorFormConfig: JOURNEY_SERVICE_API_PREFIX + 'requests/[request_id]/form',
    getTaskFormConfig : '/support/v2/employee_journeys/tasks/[task_id]/form',
    getTaskCatalogItemShow : '/support/v2/employee_journeys/tasks/[task_id]/catalog_items',
    taskFormData      : '/support/v2/employee_journeys/tasks/[task_id]',
    guestTaskFormConfig : GUEST_ITILDESK_API_PREFIX + 'tasks/[task_id]/form',
    guestTaskFormData : GUEST_ITILDESK_API_PREFIX + 'tasks/[task_id]',
    getTaskJourneyData: JOURNEY_SERVICE_API_PREFIX + 'requests/[request_id]/activities/journey_data?source=[task_id]&canonical_name=false&type=TASK',
    getGuestTaskJourneyData: GUEST_JOURNEY_SERVICE_API_PREFIX + 'requests/[request_id]/activities/journey_data?source=[task_id]&canonical_name=false&type=TASK'
  },
  solution : {
    show        : '/support/v2/solutions/articles/',
    related     : '/support/search/articles/[article_id]/related_articles?limit=10',
    feedback    : '/support/solutions/articles/',
    home        : '/support/v2/solutions',
    category    : '/support/v2/solutions/',
    folder      : '/solution/categories/[category_id].json',
    list        :  '/support/v2/solutions/folders/[folder_id]',
    search      : '/support/search/solutions',
    breadcrumbs : '/support/v2/solutions/folders/[folder_id]/parent-path',
  },
  catalog : {
    category : '/catalog/categories',
    list     : '/support/v2/catalog/items',
    show     : '/support/v2/catalog/items',
    all_items: '/catalog/items',
    child_category: '/support/catalog/categories/[category_id]/children',
  },
  journey_configs: {
    list     : JOURNEY_SERVICE_API_PREFIX + 'configs'
  },
  locations: '/cmdb/locations/hierarchy',
  assets: {
    list    : '/support/v2/tickets/user_assets',
    all     : '/support/tickets/get_all_cis'
  },
  search : {
    popular_article : '/support/v2/solutions/articles/popular',
    agents_and_requesters: '/search/autocomplete/agents_and_requesters',
    tickets: '/support/search/tickets',
    archived_tickets: '/support/search/archived_tickets',
    solutions: '/support/search/solutions',
    journey_requests: '/support/search/journeys/requests',
    catalog_items: '/support/search/catalog_items',
    changes: '/support/search/changes',
    ext_lookup: '/requested_for_choices',
    requester_search: '/ext_lookup_search/index?include_agents=true&query='
  },
  announcement : '/support/v2/announcements/',
  approval : {
    list : '/support/v2/approvals/pending'
  },
  action_items: {
    list: '/support/v2/employee_journeys/tasks',
    activity_list: JOURNEY_SERVICE_API_PREFIX + 'requests/activities'
  },
  guest_action_items: {
    list: GUEST_ITILDESK_API_PREFIX + 'tasks',
    activity_list: GUEST_JOURNEY_SERVICE_API_PREFIX + 'requests/activities'
  },
  guest_portal: {
    locations: '/support/guests/locations/hierarchy',
    catalog_items: '/support/guests/catalog_items',
    task_catalog_items: GUEST_ITILDESK_API_PREFIX + 'tasks/[task_id]/catalog_items',
    attachments: '/support/guests/attachments',
    lookup_choices: '/support/guests/lookups/choices',
    business_rules: {
      service_request: '/support/guests/catalog_items/business_rules?item_id=',
      users: '/support/guests/users/evaluate_br_conditions',
    }
  },
  onboard : {
    list     : '/support/employee_onboarding'
  },
  offboard : {
    list     : '/support/employee_offboarding'
  },
  changes : {
    list     : '/support/changes'
  },
  journeys : {
    list     : '/support/journeys',
    initiatorFormConfig: JOURNEY_SERVICE_API_PREFIX + 'configs/[journey_id]?initiator_form=true',
    initiateJourneyRequest: JOURNEY_SERVICE_API_PREFIX + 'requests',
    downloadConfigTemplate: JOURNEY_SERVICE_API_PREFIX + 'configs/templates?journeyId=',
  },
  business_rules: {
    service_request: '/support/v2/catalog/items/business_rules?item_id=',
    users: '/users/evaluate_br_conditions'
  },
  fd_integration:{
    find_availability: '/fd_integration/catalog/items/{id}/find_availability',
    locations: '/fd_integration/location_hierarchy',
    user_details: '/fd_integration/business_rules_user_details'
  },
  user_assets: {
    assets    : '/support/v2/user-assets',
    softwares : '/support/v2/user-assets/softwares',
    documents : '/support/v2/user-assets/documents'
  }, 
  surveys: {
    response: '/support/v2/tickets/[ticket_id]/csat_response/[result_id]'
  },
  rts: {
    getConnectionDetails: '/support/v2/rts?channel_name=[channel_name]&source=[source_name]'
  }
};

if(PORTAL.logged_in) {
   API_URLS.profile = {
    show                  : '/support/v2/profiles/'+USER_INFO.user_id+'/edit',
    update                : '/support/v2/profiles/'+USER_INFO.user_id,
    updateDelegation      : '/profiles/update_delegate',
    createDelegation      : '/profiles/create_delegate',
    destroyDelegation     : '/profiles/destroy_delegate',
    updatePassword        : '/profiles/'+ USER_INFO.user_id +'/change_password'
  }
}

var API_DATA_KEYS = {
  'ticket.list'                     : 'tickets',
  'post_incident_report.list' : 'post_incident_reports',
  'journey_requests.list'           : 'journey_requests',
  'solution.list'                   : ['folder', 'articles'],
  'approval.list'                   : 'approvals',
  'action_items.list'               : 'it_tasks',
  'action_items.activity_list'      : 'journey_request_activities',
  'guest_action_items.list'         : 'it_tasks',
  'guest_action_items.activity_list': 'journey_request_activities',
  'changes.list'                    : 'changes',

  'search.tickets'         : 'tickets',
  'search.solutions'       : 'solutions',
  'search.catalog_items'   : 'catalog_items',
  'search.archived_tickets': 'archived_tickets',
  'search.changes'         : 'changes',
  'search.journey_requests': 'journey_requests',

  'user_assets.assets'   : 'assets',
  'user_assets.softwares': 'softwares',
  'user_assets.documents': 'documents'
};

if(FEATURES.solution_folder_hierarchy) {
  API_DATA_KEYS['solution.list'] = ['folder', 'entities'];
}
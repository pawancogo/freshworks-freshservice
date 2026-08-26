var PROMISE_TIMEOUT = 15000;
var CURR_PAGE_CONTEXT = null, CURR_RANDOM = 100, CURR_ROUTE_FUNC_CONTEXT = null;
var ATTACHMENT_LIMIT = TEMP_FLAGS.ATTACHMENT_40MB_LIMIT_ENABLED ? 26214400 : 41943040;
var TIME_CONSTANT = 30000;
var GLOBAL_SEARCH = null;
var CUSTOM_EVENTS_ON_JQUERY = true;
var ATTACHMENT_LIMIT_INFO = TEMP_FLAGS.ATTACHMENT_40MB_LIMIT_ENABLED ? "25 MB" : "40 MB",
    EMAIL_REGEX = /^(([^<>()[\]\\.,;:\s@"]+(\.[^<>()[\]\\.,;:\s@"]+)*)|(".+"))@((\[[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\])|(([a-zA-Z\-0-9]+\.)+[a-zA-Z]{2,}))$/;

// Page Name - Url Map
var PAGE_NAME = {
  '/support/home'                               : 'portal_home',
  '/support/login'                              : 'user_login',
  '/support/signup'                             : 'user_signup',
  '/support/profile/edit'                       : 'profile_edit',
  '/support/search'                             : 'search',
  '/support/solutions'                          : 'solutions_home',
  '/support/solutions/:category_id'             : 'solutions_home',
  '/support/solutions/folders/:folder_id'       : 'article_list',
  '/support/solutions/articles/:article_id'     : 'article_view',
  // '/support/announcement/:announcementId'       : 'portal_home',
  '/support/approvals/pending'                  : 'pending_approvals',
  '/support/action_items'                       : 'action_items',
  '/support/guests'                              : 'action_items',
  '/support/catalog/items'                      : 'catalog_items',
  '/support/journeys'                           : 'journeys',
  '/support/catalog/items/:catalogId'              : 'catalog_item',
  '/support/tickets/new'                        : 'submit_ticket',
  '/support/tickets'                            : 'ticket_list',
  '/support/tickets/:ticketId'                 : 'ticket_view',
  '/support/post-incident-reports'              : 'post_incident_reports_list',
  '/support/post-incident-reports/:pirId'       : 'post_incident_report_show',
  '/support/journey_requests'                   : 'journey_requests_list',
  '/support/activations'                        : 'activation_form',
  '/support/employee_onboarding'                : 'employee_onboarding',
  '/support/employee_onboarding'                : 'employee_onboarding_new',
  '/support/employee_onboarding/:onboarding_id' : 'employee_onboarding_show',
  '/support/employee_onboarding/:tck_id'        : 'employee_onboarding_tkt_view',
  '/password_resets/:token/edit'                : 'user_password_reset',
  '/password_resets/:token'                     : 'user_password_reset',
  '/support/changes'                            : 'change_list',
  '/support/employee_offboarding'                : 'offboarding',
  '/support/employee_offboarding'                : 'offboarding_new',
  '/support/journeys/:configId'                 : 'journey_config',
  '/support/journeys/requests/:journeyId/tasks/:taskId/task': 'journey_plain_task',
  '/support/journeys/requests/:reqId/tasks/:taskId/form': 'journey_form_activity',
  '/support/journeys/requests/:reqId/activities/:activityId/tasks/:taskId/form': 'journey_form_activity',
  '/support/journeys/requests/:reqId/activities/:activityId/tasks/:taskId/sr_form': 'journey_form_activity',
  '/support/guests/journeys/requests/:journeyId/tasks/:taskId/task' : 'journey_plain_task',
  '/support/guests/journeys/requests/:reqId/tasks/:taskId/form': 'journey_form_activity',
  '/support/guests/journeys/requests/:reqId/activities/:activityId/tasks/:taskId/form': 'journey_form_activity',
  '/support/guests/journeys/requests/:journeyId/activities/:activityId/tasks/:taskId/task': 'journey_plain_task',
  '/support/journeys/requests/:journeyId/activities/:activityId/tasks/:taskId/task': 'journey_plain_task',
  '/support/journey_requests/:id'               : 'journey_request_show',
  '/support/freddy'                       : 'freddy_agent'
};

// Pages which needs login as mandatory
var UNAUTH_PAGES = [ 
  '/support/profile/edit', 
  '/support/approvals/pending',
  '/support/action_items',
  '/support/catalog/*', 
  '/support/tickets/*',
  '/support/post-incident-reports',
  '/support/post-incident-reports/*',
  '/support/employee_onboarding/*',
  '/support/changes/*',
  '/support/journeys/*',
  '/support/journey_requests/*',
  '/support/action_items'
];

var EXCL_UNAUTH = [
  '/support/tickets/new',
  '/support/guests/*'
]

var CLOUD_CONSTANT = {
  'google_drive' : I18n.t('portal.attachments.gdrive'),
  'box'          : I18n.t('portal.attachments.box'),
  'dropbox'      : I18n.t('portal.attachments.dropbox'),
  'one_drive'      : I18n.t('portal.attachments.one_drive')
};

var V2_SKINNED_PAGE_TOKENS = [
  'employee_onboarding',
  'employee_onboarding_new',
  'employee_onboarding_view',
  'employee_onboarding_tkt_view',
  'change_view',
  'change_create',
  'offboarding',
  'offboarding_new',
  'offboarding_view'
];

var APPROVALS_STATUSES = {
  '0': 'requested',
  '1': 'approved',
  '2': 'rejected',
  '3': 'cancelled',
  '4': 'not_requested',
  '5': 'peer_responded'
}

var APPROVAL_TYPES = {
  '1': 'everyone',
  '2': 'anyone',
  '3': 'majority',
  '4': 'first_responder'
}

var PAGINATE_CALLBACKS = {};
var MINI_PARA_CHAR_LIMIT = 3000;

var WORKSPACE_IDS = {
  'global_workspace': 1,
  'primary_workspace': 2
};

var SR_TYPES = ["Service Request", "Case", "Query", "Issue", "Request"];

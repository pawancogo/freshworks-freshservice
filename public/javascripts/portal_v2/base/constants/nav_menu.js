
// Nav Menu Items
var MENU_ENTRIES = [
  {
    text: I18n.t('portal.nav.home'),
    src: 'ficon-home',
    url: '/support/home',
    class: 'home',
    type: 'nav',
    show: true,
    visibilityCondition: 'true'
  }, {
    text: I18n.t('portal.nav.solutions'),
    src: 'ficon-knowledge-base',
    url: '/support/solutions',
    class: 'solution',
    img: '/images/portal_v2/solutions.svg',
    title: customTranslate('portal.card.solution.title'),
    titleTranslationPath: 'portal.card.solution.title',
    content: customTranslate('portal.card.solution.desc'),
    contentTranslationPath:'portal.card.solution.desc',
    order: 1,
    show: PORTAL.logged_in || FEATURES.solutions_enabled,
    visibilityCondition: 'PORTAL.logged_in || FEATURES.solutions_enabled'
  }, {
    text: I18n.t('portal.nav.tickets'),
    src: 'ficon-tickets',
    url: '/support/tickets',
    class: 'ticket',
    img: '/images/portal_v2/incident.svg',
    order: 1,
    type: 'nav',
    show: PORTAL.logged_in || FEATURES.incident_enabled,
    visibilityCondition: 'PORTAL.logged_in || FEATURES.incident_enabled'
  },{
    text: I18n.t('portal.nav.post_incident_reports'),
    src: 'ficon-pir',
    url: '/support/post-incident-reports',
    class: 'post-incidents-report',
    img: '/images/portal_v2/incident.svg',
    order: 1,
    type: 'nav',
    show: PORTAL.logged_in && FEATURES.post_incident_reports_enabled,
    visibilityCondition: 'PORTAL.logged_in && FEATURES.post_incident_reports_enabled'
  }, {
    text: I18n.t('portal.nav.tickets'),
    src: 'ficon-tickets',
    url: '/support/tickets/new',
    class: 'ticket',
    img: '/images/portal_v2/incident.svg',
    title: customTranslate('portal.card.incident.title'),
    titleTranslationPath: 'portal.card.incident.title',
    content: customTranslate('portal.card.incident.desc'),
    contentTranslationPath: 'portal.card.incident.desc',
    order: 2,
    type: 'card',
    show: PORTAL.logged_in || FEATURES.incident_enabled,
    visibilityCondition: 'PORTAL.logged_in || FEATURES.incident_enabled'
  }, {
    text: I18n.t('portal.nav.service_catalog'),
    src: 'ficon-service-catalog',
    url: '/support/catalog/items',
    class: 'catalog',
    img: '/images/portal_v2/service_catalog.svg',
    title: customTranslate('portal.card.service_request.title'),
    titleTranslationPath: 'portal.card.service_request.title',
    content: customTranslate('portal.card.service_request.desc'),
    contentTranslationPath: 'portal.card.service_request.desc',
    order: 3,
    show: FEATURES.service_catalog,
    visibilityCondition: 'FEATURES.service_catalog'
  }, {
    text: I18n.t('portal.home_tabs.onboard'),
    src: 'ficon-employee-onboarding',
    url: '/support/employee_onboarding',
    class: 'employee_onboarding',
    img: '/images/portal_v2/employee_onboarding.svg',
    order: 4,
    type: 'nav',
    show: FEATURES.onboarding,
    visibilityCondition: 'FEATURES.onboarding'
  },{
    text: I18n.t('portal.home_tabs.onboard'),
    src: 'ficon-employee-onboarding',
    url: '/support/employee_onboarding/new',
    class: 'employee_onboarding',
    img: '/images/portal_v2/employee_onboarding.svg',
    title: customTranslate('portal.card.onboard.title'),
    titleTranslationPath: 'portal.card.onboard.title',
    content: customTranslate('portal.card.onboard.desc'),
    contentTranslationPath: 'portal.card.onboard.desc',
    order: 5,
    type: 'card',
    show: FEATURES.onboarding,
    visibilityCondition: 'FEATURES.onboarding'
  }, {
    text: I18n.t('portal.home_tabs.change'),
    src: 'ficon-changes',
    url: '/support/changes/new',
    class: 'change',
    img: '/images/portal_v2/change.svg',
    title: customTranslate('portal.card.change.title'),
    titleTranslationPath: 'portal.card.change.title',
    content: customTranslate('portal.card.change.desc'),
    contentTranslationPath: 'portal.card.change.desc',
    order: 6,
    type: 'card',
    show: FEATURES.change,
    visibilityCondition: 'FEATURES.change'
  }, {
    text: I18n.t('portal.home_tabs.change'),
    src: 'ficon-changes',
    url: '/support/changes',
    class: 'change',
    img: '/images/portal_v2/change.svg',
    type: 'nav',
    order: 3,
    show: FEATURES.change,
    visibilityCondition: 'FEATURES.change'
  },
  {
    url: '/support/approvals/pending',
    img: '/images/portal_v2/approvals.svg',
    title: customTranslate('portal.card.approvals.title'),
    titleTranslationPath: 'portal.card.approvals.title',
    content: customTranslate('portal.card.approvals.desc'),
    contentTranslationPath: 'portal.card.approvals.desc',
    show: FEATURES.service_catalog && !FEATURES.journeys,
    visibilityCondition: 'FEATURES.service_catalog && !FEATURES.journeys',
    order: 4,
    type: 'card'
  },
  {
    url: '/support/action_items',
    img: '/images/portal_v2/approvals.svg',
    title: customTranslate('portal.card.complete_items.title'),
    titleTranslationPath: 'portal.card.complete_items.title',
    content: customTranslate('portal.card.complete_items.desc'),
    contentTranslationPath: 'portal.card.complete_items.desc',
    show: FEATURES.service_catalog && FEATURES.journeys,
    visibilityCondition: 'FEATURES.service_catalog && FEATURES.journeys',
    order: 0,
    type: 'card'
  },
  {
    text: I18n.t('portal.project_management'),
    src: 'ficon-project_mgmt',
    url: '/a/project_management/projects',
    class: 'project-management',
    img: '/images/portal_v2/new-project-management.svg',
    title: customTranslate('portal.project_management'),
    titleTranslationPath: 'portal.project_management',
    content: customTranslate('portal.project_management_desc'),
    contentTranslationPath: 'portal.project_management_desc',
    order: 7,
    show: FEATURES.project_management,
    visibilityCondition: 'FEATURES.project_management',
    external_image: '/images/portal_v2/open-in-new-tab.svg'
  },
  {
    text: I18n.t('portal.home_tabs.offboard'),
    src: 'ficon-employee-offboarding',
    url: '/support/employee_offboarding',
    class: 'employee_offboarding',
    img: '/images/portal_v2/employee_offboarding.svg',
    order: 5,
    type: 'nav',
    show: FEATURES.offboarding,
    visibilityCondition: 'FEATURES.offboarding'
  },
  {
    text: I18n.t('portal.home_tabs.offboard'),
    src: 'ficon-employee-offboarding',
    url: '/support/employee_offboarding/new',
    class: 'employee_onboarding',
    img: '/images/portal_v2/employee_offboarding.svg',
    title: customTranslate('portal.card.offboard.title'),
    titleTranslationPath: 'portal.card.offboard.title',
    content: customTranslate('portal.card.offboard.desc'),
    contentTranslationPath: 'portal.card.offboard.desc',
    order: 5,
    type: 'card',
    show: FEATURES.offboarding,
    visibilityCondition: 'FEATURES.offboarding'
  },
  {
    text: I18n.t('portal.home_tabs.journey'),
    src: 'ficon-journeys',
    url: '/support/journey_requests',
    class: 'employee_journey',
    order: 5,
    type: 'nav',
    show: PORTAL.has_initiate_journey_access || PORTAL.has_journey_requests,
    visibilityCondition: 'PORTAL.has_initiate_journey_access || PORTAL.has_journey_requests'
  },
  {
    url: '/support/journeys',
    class: 'employee_journey',
    img: '/images/portal_v2/initiate-new-journey.svg',
    title: customTranslate('portal.card.journey.title'),
    titleTranslationPath: 'portal.card.journey.title',
    content: customTranslate('portal.card.journey.desc'),
    contentTranslationPath: 'portal.card.journey.desc',
    order: 5,
    type: 'card',
    show: PORTAL.has_initiate_journey_access,
    visibilityCondition: 'PORTAL.has_initiate_journey_access'
  }
];


var REQUEST_MENU = [
  {
    className : 'service-request',
    url       : '/support/catalog/items',
    title     : I18n.t('portal.request_menu.sr_title'),
    text      : I18n.t('portal.request_menu.sr_text'),
    show      : FEATURES.service_catalog
  },
  {
    className : 'change',
    url       : '/support/changes/new',
    title     : I18n.t('portal.request_menu.change_title'),
    text      : I18n.t('portal.request_menu.change_text'),
    show      : FEATURES.change
  },
  {
    className : 'employee-journey',
    url       : '/support/journeys',
    title     : I18n.t('portal.request_menu.eoj_title'),
    text      : I18n.t('portal.request_menu.eoj_title'),
    show      : PORTAL.has_initiate_journey_access
  },
  {
    className : 'employee-onboarding',
    url       : '/support/employee_onboarding/new',
    title     : I18n.t('portal.request_menu.eob_title'),
    text      : I18n.t('portal.request_menu.eob_text'),
    show      : FEATURES.onboarding
  },
  {
    className : 'employee-offboarding',
    url       : '/support/employee_offboarding/new',
    title     : I18n.t('portal.request_menu.eof_title'),
    text      : I18n.t('portal.request_menu.eof_text'),
    show      : FEATURES.offboarding
  }
];

// For mapping Active Nav Item in nav page based on current page
var NAV_PAGE_MAP = {
  '/support/home'                               : 'home',
  '/support/login'                              : 'home',
  '/support/signup'                             : 'home',
  '/support/profile/edit'                       : 'home',
  '/support/solution'                           : 'solution',
  '/support/approvals/pending'                  : 'ticket',
  '/support/catalog'                            : 'catalog',
  '/support/ticket'                             : 'ticket',
  '/support/activations'                        : 'home',
  '/support/employee_onboarding'                : 'employee_onboarding',
  '/support/journey_requests'                   : 'employee_journey',
  '/password_resets'                            : 'home',
  '/support/changes'                            : 'change',
}

ALL_CARDS = MENU_ENTRIES.filter(function(item) {
  return item.type === 'card' || item.type === undefined;
}).sort(function(c1, c2) {
  return c1.order - c2.order;
});

MENU_ENTRIES = MENU_ENTRIES.filter(function(item) {
  return item.show;
});

NAV_MENU = MENU_ENTRIES.filter(function(item) {
  return item.type === 'nav' || item.type === undefined;
});

var CARDS = MENU_ENTRIES.filter(function(item) {
  return item.type === 'card' || item.type === undefined;
}).sort(function(c1, c2) {
  return c1.order - c2.order;
});

/* In portal builder, if there is any change to CARDS from the initial value, updates are done on top of updated CARDS
 * If there is no change to CARDS, updates are done on top of ALL_CARDS
 * To check if there is any change to CARDS, it is cloned initially
 */
var initialCardsArray = jQuery.extend(true, [], CARDS);
const SERVICE_STATUS_NAMES = {
	OPERATIONAL: 1,
	PERFORMANCE_DEGRADED: 10,
	PARTIAL_OUTAGE: 20,
	MAJOR_OUTAGE: 30,
	UNDER_MAINTENANCE: 5
}

const MAX_SERVICES = 200;

const MAX_SUB_GROUP = 10;

const TEXT_FIELD_MAX_LENGTH = 255;

const STATUS_PAGE_IMAGE_SUPPORTED_TYPES = ['image/jpeg', 'image/png', 'image/jpg'];

const STATUS_PAGE_VALIDATIONS_HASH = {
	MAX_LENGTH: 'MAX_LENGTH',
	MAX_LENGTH_1000: 'MAX_LENGTH_1000',
	PRESENCE: 'PRESENCE',
	HAS_MANY: 'HAS_MANY',
	URL: 'URL',
	PHONE: 'PHONE',
	COLOR: 'COLOR',
	ATTACHMENT: 'ATTACHMENT'
};

const STATUS_PAGE_VALIDATION_STRICT_ATTRS = [
	'name',
	'settings.description',
	'domain',
	'customDomain'
];

const INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP = {
	'NO_IMPACTED_SERVICES': 'fs.status_page.incident.form.impacted_services.no_impacted_services',
	'IMPACTED_SERVICES_NOT_CONFIGURED_WITH_SP_WITH_PERM': 'fs.status_page.incident.form.impacted_services.not_configured_with_status_page.with_permission',
	'IMPACTED_SERVICES_NOT_CONFIGURED_WITH_SP_WITHOUT_PERM': 'fs.status_page.incident.form.impacted_services.not_configured_with_status_page.without_permission',
	'IMPACTED_SERVICES_SOME_CONFIGURED_WITH_SP_WITH_PERM': 'fs.status_page.incident.form.impacted_services.some_configured_with_status_page.with_permission',
	'IMPACTED_SERVICES_SOME_CONFIGURED_WITH_SP_WITHOUT_PERM': 'fs.status_page.incident.form.impacted_services.some_configured_with_status_page.without_permission',
	'NOT_DISPLAY_BANNER_FOR_SERVICES': ''
};

const PAGE_TRANSITION_TYPES = {
	ON_CANCEL: 'ON_CANCEL',
	ON_SAVE: 'ON_SAVE'
}

const SERVICE_STATUS = (intl) => {
	return [
		{ id: SERVICE_STATUS_NAMES.OPERATIONAL, label: intl.t('fs.status_page.status.operational'), icon: 'status-page-operational' },
		{ id: SERVICE_STATUS_NAMES.PERFORMANCE_DEGRADED, label: intl.t('fs.status_page.status.perf_degraded'), icon: 'status-page-deg-perf' },
		{ id: SERVICE_STATUS_NAMES.PARTIAL_OUTAGE, label: intl.t('fs.status_page.status.partial_out'), icon: 'status-page-part-out' },
		{ id: SERVICE_STATUS_NAMES.MAJOR_OUTAGE, label: intl.t('fs.status_page.status.major_out'), icon: 'status-page-major-out' },
		// {id: SERVICE_STATUS_NAMES.UNDER_MAINTENANCE, value: intl.t('fs.status_page.status.under_maintenance', icon: 'status-page-maintenance')}
	]
}

const SERVICE_INCIDENT_STATUS = {
	ONGOING: 1,
	RESOLVED: 2
}

const MAINTENANCE_STATUS = {
	UPCOMING: 0,
	ONGOING: 1,
	COMPLETED: 2
}
const COMPONENT_TYPES = {
	SERVICE: 1,
	GROUP: 2
}

const COMPONENT_TYPE_NAMES = [
	{ type: COMPONENT_TYPES.SERVICE, modelName: 'status-service' },
	{ type: COMPONENT_TYPES.GROUP, modelName: 'status-group' }
]

// Status-pages routes (multiple status pages with :id)
const STATUS_PAGES_ROUTES = {
	INDEX: 'admin.status-pages.index',
	CREATE: 'admin.status-pages.create',
	MANAGE_CONFIG: 'admin.status-pages.show.manage-config',
	EMAIL_SETTINGS: 'admin.status-pages.show.customization.email-settings',
	EMBEDS_LIST: 'admin.status-pages.show.embeds.list.index',
	BADGES: 'admin.status-pages.show.embeds.list.badges',
	BADGES_EDIT: 'admin.status-pages.show.embeds.badges.show',
	WIDGETS: 'admin.status-pages.show.embeds.list.widgets',
	WIDGETS_EDIT: 'admin.status-pages.show.embeds.widgets.show',
	SUBSCRIBERS_INDEX: 'admin.status-pages.show.subscribers.index',
	SUBSCRIBERS_EDIT: 'admin.status-pages.show.subscribers.edit',
	SUBSCRIBERS_NEW: 'admin.status-pages.show.subscribers.new',
	MANAGE: 'admin.status-pages.show.manage.services'
}

const STATUS_PAGE_DOMAIN_SUFFIX = 'status.freshservice.com';

const STATUS_PAGE_CONFIG_CARDS = [
	{
		image: '/a/assets/images/status-page/manage.svg',
		title: 'fs.status_page.details_page.manage_statuspage',
		description: 'fs.status_page.details_page.cards.manage_statuspage.description',
		pageurl: 'admin.status-pages.show.manage.services'
	},
	{
		image: '/a/assets/images/status-page/customize-status-page.svg',
		title: 'fs.status_page.details_page.customize_page',
		description: 'fs.status_page.details_page.cards.customize_page.customize_page_description',
		pageurl: 'admin.status-pages.show.customization'
	},
	{
		image: '/a/assets/images/status-page/manage-subscriber.svg',
		title: 'fs.status_page.details_page.manage_subscribers',
		description: 'fs.status_page.details_page.manage_subscribers_description',
		pageurl: '/b/ws/:workspaceId/admin/status-pages/:statusPageId/subscribers',
		isReactPage: true
	},
	{
		image: '/a/assets/images/status-page/security-settings.svg',
		title: 'fs.status_page.details_page.security_settings',
		description: 'fs.status_page.details_page.security_settings_description',
		pageurl: 'admin.status-pages.show.security-settings' //TODO: ITOM: StatusPageSSO (The redirected url has to be changed for security settings page).
	},
	{
		image: '/a/assets/images/status-page/status-embed.svg',
		title: 'fs.status_page.status_embeds.title',
		description: 'fs.status_page.details_page.status_embed_description',
		pageurl: 'admin.status-pages.show.embeds'
	},
	{
		image: '/a/assets/images/status-page/status-template.svg',
		title: 'fs.status_page.templates.title',
		description: 'fs.status_page.templates.description',
		pageurl: '/b/ws/:workspaceId/admin/status-pages/:statusPageId/templates',
		isReactPage: true
	}
];

const STATUS_PAGE_WORKSPACE_FOR_NON_ESM = '2';

const COLOR_REGEX = /^#(?:[0-9a-fA-F]{6})$/;

// eslint-disable-next-line
const URL_REGEX = /^(?!.*:\/\/)((([a-z\d]([a-z\d-]*[a-z\d])?\.)+[a-z]{2,}|localhost)(:\d+)?(\/[-a-z\d%_.~+]*)*(\?[;&a-z\d%_.~+=-]*)?(\#[-a-z\d_]*)?)$/i;

const DISRUPTION_TYPE = {
	INCIDENT: 'Incident',
	MAINTENANCE: 'Maintenance'
};

const PREVIOUS_DEFAULT_INACCESSIBLE_THEME = {
	body_bg_color: '#ffffff',
	header_bg_color: '#ffffff',
	footer_bg_color: '#ffffff',
	tab_active_bg_color: '#ffffff',
	tab_active_color: '#475867',
	tab_inactive_bg_color: '#ffffff',
	tab_inactive_color: '#818a94',
	link_color: '#3973e6',
	link_hover_color: '#275dc7',
	divider_color: '#e2e2e2',
	button_bg_color: '#10519d',
	base_color: '#475867',
	base_font: 'System Font Stack',
	heading_color: '#12344d',
	heading_font: 'System Font Stack',
	secondary_color: '#818a94',
	secondary_font: 'System Font Stack',
};

const DEFAULT_THEME = {
	body_bg_color: '#ffffff',
	header_bg_color: '#ffffff',
	footer_bg_color: '#ffffff',
	tab_active_bg_color: '#ffffff',
	tab_active_color: '#27313b',
	tab_inactive_bg_color: '#ffffff',
	tab_inactive_color: '#3b4854',
	link_color: '#003fd2',
	link_hover_color: '#0030b3',
	divider_color: '#eaeef2',
	button_bg_color: '#276cf0',
	base_color: '#27313b',
	base_font: 'System Font Stack',
	heading_color: '#12334c',
	heading_font: 'System Font Stack',
	secondary_color: '#3b4854',
	secondary_font: 'System Font Stack',
};

const COLOR_THEME_VARIABLES = [
	'body_bg_color',
	'header_bg_color',
	'footer_bg_color',
	'tab_active_bg_color',
	'tab_active_color',
	'tab_inactive_bg_color',
	'tab_inactive_color',
	'link_color',
	'link_hover_color',
	'divider_color',
	'button_bg_color',
	'base_color',
	'heading_color',
];

const NON_COLOR_THEME_VARIABLES = ['base_font', 'heading_font', 'secondary_font'];

export {
	STATUS_PAGE_CONFIG_CARDS,
	COMPONENT_TYPES,
	COMPONENT_TYPE_NAMES,
	COLOR_REGEX,
	URL_REGEX,
	STATUS_PAGE_DOMAIN_SUFFIX,
	STATUS_PAGES_ROUTES,
	SERVICE_STATUS_NAMES,
	SERVICE_STATUS,
	SERVICE_INCIDENT_STATUS,
	MAX_SERVICES,
	MAX_SUB_GROUP,
	TEXT_FIELD_MAX_LENGTH,
	STATUS_PAGE_VALIDATIONS_HASH,
	STATUS_PAGE_IMAGE_SUPPORTED_TYPES,
	STATUS_PAGE_VALIDATION_STRICT_ATTRS,
	STATUS_PAGE_WORKSPACE_FOR_NON_ESM,
	PAGE_TRANSITION_TYPES,
	INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP,
	DISRUPTION_TYPE,
	PREVIOUS_DEFAULT_INACCESSIBLE_THEME,
	DEFAULT_THEME,
	COLOR_THEME_VARIABLES,
	NON_COLOR_THEME_VARIABLES,
	MAINTENANCE_STATUS
};

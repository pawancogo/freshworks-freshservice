const REQUEST_URLS = {
	'bulk_restore': 'services/bulk-restore?ids={ids}',
	'bulk_delete_forever': 'services/bulk-delete-forever?ids={ids}'
}

const RTS_EVENT_NAMES = {
	service_health_update: 'service_health_update'
}

const HEALTH_STATUS_ENUM = {
	needs_attention: 1,
	operational: 2
}

export const SERVICE_HEALTH_STATUS = {
	50: {
		name: 'operational',
		label: 'Operational',
		icon: 'operational'
	},
	150: {
		name: 'maintenance',
		label: 'Maintenance',
		icon: 'maintenance'
	},
	250: {
		name: 'at_risk',
		label: 'At Risk',
		icon: 'at_risk'
	},
	350: {
		name: 'degraded_performance',
		label: 'Degraded Performance',
		icon: 'degraded_performance'
	},
	450: {
		name: 'partial_outage',
		label: 'Partial Outage',
		icon: 'partial_outage'
	},
	600: {
		name: 'major_outage',
		label: 'Major Outage',
		icon: 'major_outage'
	}
};

const HEALTH_STATUS = (intl) => {
	return {
		needs_attention: intl.t('fs.services.status.needs_attention'),
		operational: intl.t('fs.services.status.operational')
	}
}

const HEALTH_STATUS_OPTIONS = (intl) => {
	const obj = HEALTH_STATUS(intl);
	return Object.keys(obj).map((key) => ({
		id: key,
		value: obj[key]
	}))
}

const SERVICE_TYPE_REF_ID = '105000000000000';

const MAX_VIEW_COUNT = 3;

const CHANGE_FILTER_URL = 'changes/filtered_index';

const TABS = [
	{
		label: 'fs.services.overview',
		component: 'module-ams/services/details/overview',
		name: 'overview'
	},
	{
		label: 'fs.applications.detail.tabs.relationships',
		component: 'module-ams/services/details/relationships',
		name: 'relationships'
	},
	{
		label: 'fs.services.associations.name',
		component: 'module-ams/services/details/associations',
		name: 'associations',
	},
	{
		label: 'fs.services.alert_configurations.title',
		component: 'module-ams/services/details/alert-configurations',
		name: 'alert-configurations',
		hasIntegrations: true,
		paneItemClass: 'alert-configurations'
	},
	{
		label: 'fs.services.activities',
		component: 'module-ams/services/details/activities',
		name: 'activities'
	},
];

const LIST_ITEMS_PER_PAGE = 30;

const SERVICE_MAPPING_TYPE = {
	NO_MAPPING: 0,
	DEFAULT_MAPPING: 1,
	REGEX_MAPPING: 2
};

const SERVICE_TYPE_REF_MAX = 105999999999999;
const SERVICE_TYPE_REF_MIN = 105000000000000;

const DISMISSED_SERVICE_TAB_NAME = 'dismissed-services';

const AMS_RELATED_SERVICES_QUERY_PARAM = {
	services: 'ids',
	alerts: 'alert_ids',
	archived_alerts: 'archived_alert_ids',
	integrations: 'integration_ids',
}

export {
	SERVICE_TYPE_REF_ID,
	SERVICE_TYPE_REF_MAX,
	SERVICE_TYPE_REF_MIN,
	HEALTH_STATUS_ENUM,
	HEALTH_STATUS,
	HEALTH_STATUS_OPTIONS,
	TABS,
	MAX_VIEW_COUNT,
	LIST_ITEMS_PER_PAGE,
	SERVICE_MAPPING_TYPE,
	CHANGE_FILTER_URL,
	REQUEST_URLS,
	RTS_EVENT_NAMES,
	DISMISSED_SERVICE_TAB_NAME,
	AMS_RELATED_SERVICES_QUERY_PARAM
};

const INCIDENT_STATUSES_ID_DETAILS_MAP = {
	1: {
		statusClass: 'warning',
		labelKey: 'fs.common.ongoing',
	},
	2: {
		statusClass: 'success',
		labelKey: 'fs.common.resolved',
	},
};

const MAINTENANCE_STATUSES_ID_DETAILS_MAP = {
	0: {
		statusClass: 'grey',
		labelKey: 'fs.status_page.schedule_maintenance.status.upcoming',
	},
	1: {
		statusClass: 'warning',
		labelKey: 'fs.common.ongoing',
	},
	2: {
		statusClass: 'success',
		labelKey: 'fs.status_page.schedule_maintenance.status.completed',
	},
};

const SERVICE_STATUS_ICON_MAP = {
	1: 'status-page-operational',
	5: 'status-page-maintenance',
	10: 'status-page-deg-perf',
	20: 'status-page-part-out',
	30: 'status-page-major-out'
}

const STATUS_PAGES_URLS = {
	SERVICE_SETTINGS: '/ws/:workspaceId/a/admin/status-pages/:statusPageId/manage/services'
}

export {
	INCIDENT_STATUSES_ID_DETAILS_MAP,
	MAINTENANCE_STATUSES_ID_DETAILS_MAP,
	SERVICE_STATUS_ICON_MAP,
	STATUS_PAGES_URLS
};

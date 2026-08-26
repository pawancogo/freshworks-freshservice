const TABS = [{
		name: 'settings',
		render: true,
		component: 'federated/sharepoint/tabs/settings'
	},{
		name: 'logs',
		render: true,
		component: 'federated/sharepoint/tabs/logs'
	}];

const SYNC_STATUS_MAPPING = (isLogPage=false)=>{
	const syncedTranslationKey = isLogPage ? 'fs.common.successful' : `${TRANSLATION_PREFIX}.sync_successful`;
	return {
		"SYNCING": {
			icon: "in-progress",
			iconClass: "ember-svg size-16 load-spinner ember-loader",
			translationKey: `${TRANSLATION_PREFIX}.syncing`,
			tagClass: "ember-badge-info"
		},
		"SUCCEEDED": {
			icon: "green-circle-tick",
			iconClass: "ember-svg size-16",
			translationKey: syncedTranslationKey,
			tagClass: "ember-badge-success"
		},
		"PARTIALLY_SUCCEEDED": {
			icon: "warning",
			iconClass: "ember-svg size-16",
			translationKey: isLogPage ? `${TRANSLATION_PREFIX}.partially_successful` : `${TRANSLATION_PREFIX}.sync_partially_successful`,
			tagClass: "ember-badge-warning"
		},
		"FAILED": {
			icon: "alert",
			iconClass: "ember-svg size-16",
			translationKey: isLogPage ? `${TRANSLATION_PREFIX}.failed` : `${TRANSLATION_PREFIX}.sync_failed`,
			tagClass: "ember-badge-error"
		},
		"INCOMPLETE": {
			icon: "green-circle-tick",
			iconClass: "ember-svg size-16",
			translationKey: syncedTranslationKey,
			tagClass: "ember-badge-success"
		},
		"STOPPING": {
			icon: "alert",
			iconClass: "ember-svg size-16",
			translationKey: isLogPage ? `${TRANSLATION_PREFIX}.stopping` : `${TRANSLATION_PREFIX}.sync_stopping`,
			tagClass: "ember-badge-warning"
		},
		"ABORTED": {
			icon: "alert",
			iconClass: "ember-svg size-16",
			translationKey: isLogPage ? `${TRANSLATION_PREFIX}.aborted` : `${TRANSLATION_PREFIX}.sync_aborted`,
			tagClass: "ember-badge-error"
		},
		"SYNCING_INDEXING": {
			icon: "in-progress",
			iconClass: "ember-svg size-16 load-spinner ember-loader",
			translationKey: `${TRANSLATION_PREFIX}.syncing`,
			tagClass: "ember-badge-info"
		}
	}
}

const TRANSLATION_PREFIX = 'fs.federated.sharepoint'

const getLogsTableHeaders = (currentAccount) => {
	const isEnhancedSharepointSyncLogsEnabled = currentAccount.hasTempFeature('mee_sharepoint_sync_logs');

	const LOGS_TABLE_HEADERS = [
		{
			label: isEnhancedSharepointSyncLogsEnabled ? 'fs.common.date.time' :`${TRANSLATION_PREFIX}.last_synced`,
			valuePath: 'startTime',
			name: 'start_time',
			isSortable: false,
			headerCellClassNames: 'cell-logs-header-start_time',
			cellClassNames: 'cell-logs-item-start_time'
		},
		{
			label: `${TRANSLATION_PREFIX}.sync_status`,
			valuePath: 'status',
			name: 'status',
			headerCellClassNames: 'cell-logs-header-status',
			cellClassNames: 'cell-logs-item-status',
			cellComponent: 'federated/sharepoint/log-table-cells/sync-status',
			isSortable: false
		},
		{
			label: `${TRANSLATION_PREFIX}.added`,
			valuePath: 'docsAdded',
			name: 'added',
			headerCellClassNames: 'cell-logs-header-added',
			cellClassNames: 'cell-logs-item-count',
			isSortable: false
		},
		{
			label: `${TRANSLATION_PREFIX}.deleted`,
			valuePath: 'docsDeleted',
			name: 'deleted',
			headerCellClassNames: 'cell-logs-header-deleted',
			cellClassNames: 'cell-logs-item-count',
			isSortable: false
		},
		{
			label: `${TRANSLATION_PREFIX}.modified`,
			valuePath: 'docsModified',
			name: 'modified',
			headerCellClassNames: 'cell-logs-header-modified',
			cellClassNames: 'cell-logs-item-count',
			isSortable: false
		},
		{
			label: `${TRANSLATION_PREFIX}.failed`,
			name: 'failed',
			headerCellClassNames: 'cell-logs-header-failed',
			cellClassNames: 'cell-logs-item-count',
			...(isEnhancedSharepointSyncLogsEnabled && { cellComponent: 'federated/sharepoint/log-table-cells/view-details' }),
			...(!isEnhancedSharepointSyncLogsEnabled && { valuePath: 'docsFailed' }),
			isSortable: false
		},
		...(isEnhancedSharepointSyncLogsEnabled ? [] : [{
			label: `${TRANSLATION_PREFIX}.details`,
			valuePath: 'details',
			name: 'message',
			headerCellClassNames: 'cell-logs-header-message',
			cellClassNames: 'cell-logs-item-message',
			isSortable: false
		}])
	];

	return LOGS_TABLE_HEADERS;
}

const LOGS_MODULE_CONFIG = {
	module: 'federated'
}

const SYNCING_STATUS_CODES = ['SYNCING', 'SYNCING_INDEXING'];
const INPROGRESS_STATUS_CODES = [...SYNCING_STATUS_CODES, 'STOPPING'];

/**
 * "INCOMPLETE" status code mean sync is successful but some file contents are not synced (say empty file or unsupported file type)
 * As sync is succesful and more info about it can be viewed in logs tab, we are considering "INCOMPLETE" as "SUCCEEDED" 
 */
const SUCCEEDED_STATUS_CODES = ['SUCCEEDED', 'INCOMPLETE'];
const MAX_SITES_COUNT = 100;
const NEARING_MAX_SITES_COUNT = MAX_SITES_COUNT - 10;
const LEARN_MORE_LINK = "https://support.freshservice.com/en/support/solutions/articles/50000009529"
const LOGS_LIMIT = 30;
const MIN_SITES_TO_SHOW = 4;

export {
	TABS,
	SYNC_STATUS_MAPPING,
	getLogsTableHeaders,
	LOGS_MODULE_CONFIG,
	SYNCING_STATUS_CODES,
	INPROGRESS_STATUS_CODES,
	NEARING_MAX_SITES_COUNT,
	MAX_SITES_COUNT,
	LEARN_MORE_LINK,
	LOGS_LIMIT,
	MIN_SITES_TO_SHOW,
	SUCCEEDED_STATUS_CODES
}

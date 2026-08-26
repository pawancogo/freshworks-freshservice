const SELECT_ALL_PHASE = "all";
const statusRootKey = 'fs.journeys.journey_requests.entity_states';

const REQUEST_STATUS_LABEL_MAPPING = {
	INITIATED               : `${statusRootKey}.initiated`,
	IN_PROGRESS             : `${statusRootKey}.in_progress`,
	COMPLETED               : `${statusRootKey}.completed`,
	CANCELLATION_IN_PROGRESS: `${statusRootKey}.cancellation_in_progress`,
	CANCELLED               : `${statusRootKey}.cancelled`,
	EXPIRED                 : `${statusRootKey}.expired`,
	FAILED                  : `${statusRootKey}.failed`,
	DELETION_IN_PROGRESS    : `${statusRootKey}.deletion_in_progress`,
	DELETED                 : `${statusRootKey}.deleted`
}

const REQUEST_STATUS_BADGE_MAPPING = {
	INITIATED               : 'info',
	IN_PROGRESS             : 'info',
	COMPLETED               : 'success',
	CANCELLATION_IN_PROGRESS: 'warning',
	CANCELLED               : 'error',
	EXPIRED                 : 'error',
	FAILED                  : 'error',
	DELETION_IN_PROGRESS    : 'error',
	DELETED                 : 'error'
};

const STATUS_NOT_SHOWN_IN_LIST = ['DELETION_IN_PROGRESS', 'DELETED'];

const PHASE_STATUS_STYLE_MAPPING = {
	TO_BE_INITIATED: {
			badgeClass: '',
			icon      : 'ficon-bangle phase-not-started'
	},
	IN_PROGRESS: {
			badgeClass: 'ember-badge-info',
			icon      : 'ficon-progress phase-in-progress'
	},
	COMPLETED: {	
			badgeClass: 'ember-badge-success',
			icon      : 'ficon-circle-checkmark-filled phase-completed'
	},
	SKIP_IN_PROGRESS: {
			badgeClass: '',
			icon      : 'ficon-bangle phase-skip-in-progress'
	},
	SKIPPED: {
		badgeClass: 'ember-badge-warning',
		icon      : 'ficon-bangle phase-skipped'
	},
	CANCELLATION_IN_PROGRESS: {
		badgeClass: 'ember-badge-warning',
		icon      : 'ficon-bangle phase-cancellation-in-progress'
	},
	CANCELLED: {
		badgeClass: 'ember-badge-error',
		icon      : 'ficon-bangle phase-cancelled'
	},
	FAILED: {
		badgeClass: 'ember-badge-error',
		icon      : 'ficon-bangle phase-failed'
	}
};

const ACTIVITY_TYPE_MAP = {
	email: 'EMAIL',
  service_request: 'SERVICE_REQUEST',
  task: 'PLAIN',
  form: 'FORM',
  approval: 'APPROVAL'
}

const ACTIVITY_TYPE_ICON_LABEL_MAPPING = (intl) => {
  const rootKey = 'fs.journeys.journey_requests.activity_type';
	return {
		[ACTIVITY_TYPE_MAP.email]: {
			iconName: 'dew-email',
			activityCardIconName: 'dew-email',
			label: intl.t(`${rootKey}.email`)
		},
		[ACTIVITY_TYPE_MAP.service_request]: {
			iconName: 'dew-ticket',
			activityCardIconName: 'dew-ticket',
			label: intl.t(`${rootKey}.ticket`)
		},
		[ACTIVITY_TYPE_MAP.task]: {
			iconName: 'dew-plain-task',
			activityCardIconName: 'dew-plain-task',
			label: intl.t(`${rootKey}.task`)
		},
		[ACTIVITY_TYPE_MAP.form]: {
			iconName: 'dew-form-task',
			activityCardIconName: 'dew-form-task',
			label: intl.t(`${rootKey}.form`)
		},
		[ACTIVITY_TYPE_MAP.approval]: {
			iconName: 'dew-approval',
			activityCardIconName: 'dew-approval',
			label: intl.t(`${rootKey}.approval`)
		}
	}
};

const ACTIVITY_STATE_STYLE_MAPPING = (intl) => {
	const rootKey = 'fs.journeys.journey_requests.activity_state';
	return {
		OVER_DUE: {
			style: 'ember-badge-error',
			label: intl.t(`${rootKey}.overdue`)
		},
		ALMOST_DUE: {
			style: 'ember-badge-warning',
			label: intl.t(`${rootKey}.almost_due`)
		}
	};
};

const ACTIVITY_FILTER_CONFIG = {
	module: 'journey-request-activity',
	hideSearchField: true,
	workspaceNotApplicable: true,
	additionalDateRangeFields: ['due_date']
};

const JOURNEY_ENTITY_STATUS_MAP = {
	to_be_initiated: 'TO_BE_INITIATED',
	initiated: 'INITIATED',
	in_progress: 'IN_PROGRESS',
	cancellation_in_progress: 'CANCELLATION_IN_PROGRESS',
	cancelled: 'CANCELLED',
	deletion_in_progress: 'DELETION_IN_PROGRESS',
	skip_in_progress: 'SKIP_IN_PROGRESS',
	skipped: 'SKIPPED',
	completed: 'COMPLETED',
	failed: 'FAILED'
}

const JOURNEY_REQUEST_ACTIVITY_PERMISSION_MAP = {
	can_skip: 'SKIP_JOURNEY_REQUEST_ACTIVITY',
	can_update: 'EDIT_JOURNEY_REQUEST_ACTIVITY'
}

const JOURNEY_ENTITY_STATUS_LABEL_MAPPING = (intl) => {
	const rootKey = 'fs.journeys.journey_requests.entity_states';
	return Object.keys(JOURNEY_ENTITY_STATUS_MAP).reduce((statusLabelMap, key) => {
		statusLabelMap[JOURNEY_ENTITY_STATUS_MAP[key]] = intl.t(`${rootKey}.${JOURNEY_ENTITY_STATUS_MAP[key].toLowerCase()}`);
		return statusLabelMap;
	}, {});
};

const JOURNEY_REQUEST_PRIVILEGES = {
  VIEW: 'VIEW_JOURNEY_REQUESTS',
  EDIT: 'EDIT_JOURNEY_REQUESTS',
  CANCEL: 'CANCEL_JOURNEY_REQUESTS',
  DELETE: 'DELETE_JOURNEY_REQUESTS'
};

const JOURNEY_REQUEST_CHANNELS = {
	detailViewChannel: 'fs_journey_request_detail_view_',
	listViewChannel: 'fs_journey_request_list_view'
};

const ACTIVITY_STATUS_REASON_CODE_MAP = {
	skipped_by_user: 'skipped_by_user',
	activity_conditions_not_met: 'activity_conditions_not_met'
}

const JOURNEY_REQUEST_PHASE_CODE_MAP = {
	phase_conditions_not_met: 'phase_conditions_not_met',
	phase_skipped_due_to_parent_phase: 'phase_skipped_due_to_parent_phase'
}

const ERROR_CODES = {
	RESOURCE_NOT_FOUND: 'RESOURCE_NOT_FOUND'
}

const JOURNEY_REQUEST_PROP_ACCESSOR_PATHS = {
	itemTitleKey: 'title',
	statusTextKey: 'statusText',
	modelIdKey: 'displayId'
}

export {
	SELECT_ALL_PHASE,
	ACTIVITY_TYPE_MAP,
	REQUEST_STATUS_LABEL_MAPPING,
	REQUEST_STATUS_BADGE_MAPPING,
	STATUS_NOT_SHOWN_IN_LIST,
	PHASE_STATUS_STYLE_MAPPING,
	ACTIVITY_TYPE_ICON_LABEL_MAPPING,
	ACTIVITY_STATE_STYLE_MAPPING,
	ACTIVITY_FILTER_CONFIG,
	JOURNEY_ENTITY_STATUS_LABEL_MAPPING,
	JOURNEY_ENTITY_STATUS_MAP,
	JOURNEY_REQUEST_PRIVILEGES,
	JOURNEY_REQUEST_CHANNELS,
	JOURNEY_REQUEST_ACTIVITY_PERMISSION_MAP,
	ACTIVITY_STATUS_REASON_CODE_MAP,
	JOURNEY_REQUEST_PHASE_CODE_MAP,
	ERROR_CODES,
	JOURNEY_REQUEST_PROP_ACCESSOR_PATHS
}

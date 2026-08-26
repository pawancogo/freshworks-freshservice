// Approvals related constants

const UPDATE_APPROVAL_URL = `approvals/{id}`;
const UPDATE_APPROVAL_MODULE_URL = `{moduleName}/{displayId}/approvals/{id}`;
const SUPPORT_LOGIN_URL  = "support/login";

// Requester Feedback related constants

const FETCH_REQ_FEEDBACK_URL  = `csat_response`;
const CSAT_RESPOSNE_URL  = `csat_response?entity_id={entityId}&per_page=100`;


const CSAT_RATING_SVG_PATHS = {
	"csat_101": "/a/assets/images/module-tickets/csat-rating/csat_101.svg",
	"csat_102": "/a/assets/images/module-tickets/csat-rating/csat_102.svg",
	"csat_201": "/a/assets/images/module-tickets/csat-rating/csat_201.svg",
	"csat_301": "/a/assets/images/module-tickets/csat-rating/csat_301.svg",
	"csat_302": "/a/assets/images/module-tickets/csat-rating/csat_302.svg"
}

const RATING_QUESTION_TYPE_ID = 4;
const TEXT_QUESTION_TYPE_ID = 3;

// Status related constants
const MODULES_WITH_DUEBY = ["tickets", "problems", "changes"];
const MODULES_WITH_EDIT_DUEBY_IN_SUMMARY = ['tickets', 'changes', 'problems'];
const TIMER_CLOCK = 'dew-timer-clock-';

const UPDATE_DUE_BY = `%@/%@/update-properties`;

const CUSTOM_DATE_PICKER_TRANSLATIONS = {
	cancel: 'fs.common.cancel',
	update: 'fs.common.update',
	date: 'fs.common.date.date',
	time: 'fs.common.date.time',
	last_month: 'fs.common.date.last_month',
	next_month: 'fs.common.date.next_month',
	month: 'fs.common.month',
	year: 'fs.common.year'
}

const CUSTOM_DATE_MENU_OPTIONS = (intl) => {
	return [{
		name: 'today',
		label: intl.t('fs.common.date.today')
	}, {
		name: 'tomorrow',
		label: intl.t('fs.common.date.tomorrow')
	}, {
		name: 'week',
		label: intl.t('fs.common.date.this_week')
	}, {
		name: 'nextweek',
		label: intl.t('fs.common.date.next_week')
	}, {
		name: 'thismonth',
		label: intl.t('fs.common.date.this_month')
	}, {
		name: 'custom-date-picker',
		label: intl.t('fs.common.date.pick_date'),
		custom: true
	}];
};

export {
	MODULES_WITH_DUEBY,
	MODULES_WITH_EDIT_DUEBY_IN_SUMMARY,
	UPDATE_APPROVAL_URL,
	UPDATE_APPROVAL_MODULE_URL,
	CSAT_RATING_SVG_PATHS,
	FETCH_REQ_FEEDBACK_URL,
	CSAT_RESPOSNE_URL,
	RATING_QUESTION_TYPE_ID,
	TEXT_QUESTION_TYPE_ID,
	TIMER_CLOCK,
	SUPPORT_LOGIN_URL,
	UPDATE_DUE_BY,
	CUSTOM_DATE_MENU_OPTIONS,
	CUSTOM_DATE_PICKER_TRANSLATIONS,
};

// eslint-disable-next-line
const URL_REGEX = /^(?:(?:(?:https?|ftp):)?\/\/)(?:(?:[^\]\[?\/<~#`!@$^&*()+=}|:";',>{ ]|%[0-9A-Fa-f]{2})+(?::(?:[^\]\[?\/<~#`!@$^&*()+=}|:";',>{ ]|%[0-9A-Fa-f]{2})*)?@)?(?:(?!(?:10|127)(?:\.\d{1,3}){3})(?!(?:169\.254|192\.168)(?:\.\d{1,3}){2})(?!172\.(?:1[6-9]|2\d|3[0-1])(?:\.\d{1,3}){2})(?:[1-9]\d?|1\d\d|2[01]\d|22[0-3])(?:\.(?:1?\d{1,2}|2[0-4]\d|25[0-5])){2}(?:\.(?:[1-9]\d?|1\d\d|2[0-4]\d|25[0-4]))|(?:(?:[a-z0-9\u00a1-\uffff][a-z0-9\u00a1-\uffff_-]{0,62})?[a-z0-9\u00a1-\uffff]\.)+(?:[a-z\u00a1-\uffff]{2,}\.?))(?::\d{2,5})?(?:[/?#]\S*)?$/i;

// eslint-disable-next-line
const EMAIL_VALIDATION_REGEX = /^[a-z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[a-z0-9!#$%&'*+/=?^_`{|}~-]+)*@(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]*[a-z0-9])?$/i;

const APP_NAME = 'Freshservice';

// Product display names by account type (aligned with config/locales en.yml getting_started_enhanced / msp_getting_started_enhanced / esm_getting_started_enhanced)
const PRODUCT_DISPLAY_NAME_ITSM = 'Freshservice';
const PRODUCT_DISPLAY_NAME_MSP = 'Freshservice for MSPs';
const PRODUCT_DISPLAY_NAME_ESM = 'Freshservice for Business Teams';

// Entity prefixes
const INCIDENT_ID_PREFIX = '#INC-';
const ALERT_ID_PREFIX = '#Alert-';
const PO_PREFIX = 'PO-';
const SERVICE_REQUEST_TICKET_PREFIX = '#SR-';

const FREDDY = 'Freddy';
const MAJOR_INCIDENT = 'Major Incident';
const MAJOR_INCIDENT_TYPE = "major_incident";

const PERIODIC_EXECUTOR_DEFAULT_INTERVAL = 10000;

const URLS = {
	USER_PROFILE_IMG_URL: `users/%@/profile_image_no_blank?hashval=%@`,
	FORM_FIELD_URL: 'admin/templates/form_fields',
	USER_PROFILE_URL: `/users/{user}`,
	FC_AUDIO_FETCH_URL: 'channel/phone/settings/play_recording',
	FRESHID_V2_USER_INFO: `freshid/user_info?new_email=%@&old_email=%@`,
	RUBULAR_LINK: 'https://rubular.com/' // External link provided for validating the regular expression given.
};

const FRESHSERVICE_MOBILE_APP = {
	'ANDROID': 'https://play.google.com/store/apps/details?id=com.freshservice.helpdesk&hl=en_IN',
	'IOS': 'https://apps.apple.com/in/app/freshservice/id891265220'
}

const EMAIL_REGEX = /(\b[-a-zA-Z0-9.'-_~!$&()*+;=:%+]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,15}\b)/;
const TIME_DURATION_REGEX = /(^[0-9]*$)|(^[0-9]*:([0-5][0-9]{0,1}|[0-9])$)|(^[0-9]*\.{1}[0-9]+$)/;

const APP_READY_EVENT = 'frontend-app-loaded';

const BYTES_TO_MB_CONVERTER = 1024*1024;

const DOMAIN_REGEX = /^[A-Za-z0-9][A-Za-z0-9-]*[A-Za-z0-9]$/;

const SYSTEM_USER = (intl) => {
	const systemName = intl.t("fs.common.system")
	return {
		id: 0,
		name: systemName,
		displayName: systemName
	}
}

const FEATURE_DOWNGRADE_CODE = 'require_feature';

export {
	URL_REGEX,
	APP_NAME,
	PRODUCT_DISPLAY_NAME_ITSM,
	PRODUCT_DISPLAY_NAME_MSP,
	PRODUCT_DISPLAY_NAME_ESM,
	INCIDENT_ID_PREFIX,
	PO_PREFIX,
	ALERT_ID_PREFIX,
	SERVICE_REQUEST_TICKET_PREFIX,
	PERIODIC_EXECUTOR_DEFAULT_INTERVAL,
	URLS,
	FRESHSERVICE_MOBILE_APP,
	EMAIL_REGEX,
	TIME_DURATION_REGEX,
	FREDDY,
	EMAIL_VALIDATION_REGEX,
	APP_READY_EVENT,
	BYTES_TO_MB_CONVERTER,
	MAJOR_INCIDENT,
	MAJOR_INCIDENT_TYPE,
	DOMAIN_REGEX,
	SYSTEM_USER,
	FEATURE_DOWNGRADE_CODE
};

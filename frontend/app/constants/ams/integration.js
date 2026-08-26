const INTEGRATIONS_PER_PAGE = 30; // as per with backend

const INTEGRATION_STATES = {
	DRAFT   : 1,
	ENABLED : 2,
	DISABLED: 3,
	BLOCKED: 4
};

// Step number vs step route name
const STEP_ROUTE_MAP = {
	1: 'configuration',
	2: 'field-mapping',
	3: 'severity-mapping',
	4: 'authorization'
}

const ALERT_INTEGRATION_DETAILS_DYNAMIC_FORM = {
	name: 'integration-details-form',
	formOptions: { class: 'ember-form enhanced-edit-form-container', reApplyValidations: true },
	fields: [
		{
			name: 'name',
			label: 'fs.ams.admin.integration.form.label_for_name',
			placeholder: 'fs.ams.admin.integration.placeholders.int_name',
			inputType: 'text-field',
			editable: true,
			required: true,
			autocomplete: 'off',
			fieldClasses: 'integration-name',
		},
		{
			name: 'description',
			inputType: 'render-component',
			fieldOptions: {
				componentPath: 'ui-components/toggle-reveal-field',
				propertyPath: 'description',
				label: 'fs.common.add_desc',
			},
			fields: [
				{
					name: 'description',
					label: 'fs.form.label_for_description',
					placeholder:'fs.ams.admin.integration.placeholders.int_desc',
					inputType: 'textarea-field',
					editable: true,
					autocomplete: 'off',
				},
			],
		}
	]
};

// TODO: Remove - after alert ingestion enabled to all accounts
const RESOURCE_FIELDS = {
	default: { key: 'resource', name: 'fs.ams.attrs.resource', required: true, allows_multiple: false },
	d42: { key: 'resource', name: 'fs.common.placeholder.modules.alert.alert_resource', required: true, allows_multiple: false }
};

const createFields = (resourceType) => [
	{ key: 'message', name: 'fs.ams.list.subject', required: false, allows_multiple: false },
	{ key: 'description', name: 'fs.common.description', required: false, allows_multiple: false },
	{ key: 'node', name: 'fs.ams.attrs.node', required: false, allows_multiple: false },
	RESOURCE_FIELDS[resourceType],
	{ key: 'metric_name', name: 'fs.ams.attrs.metric_name', required: true, allows_multiple: false },
	{ key: 'metric_value', name: 'fs.ams.details.metric_value', required: false, allows_multiple: false },
	{ key: 'occurrence_time', name: 'fs.ams.attrs.created_at', required: false, allows_multiple: false },
	{ key: 'tags', name: 'fs.ams.list.tags', required: false, allows_multiple: true },
	{ key: 'additional_info', name: 'fs.ams.attrs.additional_information', required: false, allows_multiple: true },
	{ key: 'severity', name: 'fs.ams.list.severity', required: true, allows_multiple: false }
];

const PAYLOAD_MAPPING_FIELDS_NEW = createFields('default');
const PAYLOAD_MAPPING_FIELDS_NEW_D42 = createFields('d42');

const ALERT_FIELDS_FOR_EMAIL = [
	{ key: 'message', name: 'fs.ams.list.message'},
	{ key: 'severity', name: 'fs.ams.list.severity'},
	{ key: 'node', name: 'fs.ams.attrs.node'},
	{ key: 'resource', name: 'fs.ams.attrs.resource'},
	{ key: 'metric_name', name: 'fs.ams.attrs.metric_name'},
	{ key: 'metric_value', name: 'fs.ams.details.metric_value'}
];

const FIELD_MAPPING_VALIDATIONS = {
	TAGS           : { MIN: 1, MAX: 20 },
	TAGS_OLD       : { MIN: 1, MAX: 5 },
	ADDITIONAL_INFO: { MIN: 1, MAX: 30 },
	ALERT_AGGREGATION_FIELDS: { MIN: 1, MAX: 2 }
}

const REOPEN_TIMINGS = (intl) => {
	return [
		{ value: '60', label: intl.t("fs.ams.admin.alert_integration.advanced_settings.reopen.minutes", { time: '60' }) },
		{ value: '45', label: intl.t("fs.ams.admin.alert_integration.advanced_settings.reopen.minutes", { time: '45' }) },
		{ value: '30', label: intl.t("fs.ams.admin.alert_integration.advanced_settings.reopen.minutes", { time: '30' }) },
		{ value: '20', label: intl.t("fs.ams.admin.alert_integration.advanced_settings.reopen.minutes", { time: '20' }) },
		{ value: '10', label: intl.t("fs.ams.admin.alert_integration.advanced_settings.reopen.minutes", { time: '10' }) },
	]
};

const REOPEN_INTERVAL_TYPES = [
	{ multiplier: 1, value: 'minutes', label: 'fs.common.time_variants.minutes' },
	{ multiplier: 60, value: 'hours', label: 'fs.common.time_variants.hours' }
];

const REOPEN_INTERVAL_LIMITS = {
	MINUTES: { MAX: 60, MIN: 0, MIN_OLD: 10 },
	HOURS: { MAX: 24, MIN: 2 },
};

const AGGREGATION_INTERVAL_LIMITS = {
	MIN: 1,
	MAX: 30
}

const AUTH_INPUT_TYPE = [
	{ value: 'header', label: 'fs.ams.admin.integration.steps.step4-content.header'},
	{ value: 'params', label: 'fs.ams.admin.integration.steps.step4-content.params'}
];

const ALERT_AGGREGATION_FIELDS_BASE = (intl) => [
	{ key: 'metric_name', name: intl.t("fs.ams.attrs.metric_name") },
	{ key: 'node', name: intl.t("fs.ams.attrs.node") },
	{ key: 'message', name: intl.t("fs.ams.list.message") },
];

const ALERT_AGGREGATION_FIELDS = (intl) => [
	{ key: 'resource', name: intl.t("fs.ams.attrs.resource") },
	...ALERT_AGGREGATION_FIELDS_BASE(intl),
];

const ALERT_AGGREGATION_FIELDS_D42 = (intl) => [
	{ key: 'resource', name: intl.t("fs.common.placeholder.modules.alert.alert_resource") },
	...ALERT_AGGREGATION_FIELDS_BASE(intl),
];

const ALERT_AGGREGATION_EMAIL_FIELDS = (intl) => {
	return [
		{ key: 'subject', name: intl.t("fs.ams.admin.alert_integration.email_integration.email_subject") }
	]
};

const SAMPLE_EMAIL_PAYLOAD_FORM = (intl, formClass = '') => {
	return {
		name: 'sample-email-form',
		formOptions: { class: `ember-form ${formClass}`, reApplyValidations: true },
		fields: [
			{
				name: 'from',
				label: intl.t('fs.ams.admin.alert_integration.email_integration.from'),
				placeholder: intl.t('fs.ams.admin.alert_integration.email_integration.sample_email_payload.placeholder.from'),
				inputType: 'text-field',
				editable: true,
				required: true,
				fieldClasses:'email-sample-from',
				autocomplete: 'off',
			},
			{
				name: 'subject',
				label: intl.t('fs.ams.admin.alert_integration.email_integration.subject'),
				placeholder: intl.t('fs.ams.admin.alert_integration.email_integration.sample_email_payload.placeholder.subject'),
				inputType: 'text-field',
				editable: true,
				required: true,
				fieldClasses:'email-sample-subject',
				autocomplete: 'off',
			},
			{
				name: 'body',
				inputType: 'render-component',
				fieldClasses:'email-sample-body',
				fieldOptions: {
					componentPath: 'ui-components/tabbed-text-area-inputs',
					customFieldOptions: {
						label:intl.t('fs.ams.admin.alert_integration.email_integration.body'),
						required:true,
						fields: [
							{
								name: 'bodyText',
								label: intl.t('fs.ams.admin.mtool.preview.text'),
								placeholder: intl.t('fs.ams.admin.alert_integration.email_integration.sample_email_payload.placeholder.content'),
								editable: true,
								required: true,
								autocomplete: 'off',
							},
							{
								name: 'bodyHtml',
								label: intl.t('fs.ams.admin.mtool.preview.html_code'),
								placeholder: intl.t('fs.ams.admin.alert_integration.email_integration.sample_email_payload.placeholder.content'),
								editable: true,
								required: true,
								autocomplete: 'off',
							}
						]
					}
				},
			}
		]
	}
};


const EMAIL_COMPONENTS = [
	{ key:'subject', name: 'fs.ams.admin.alert_integration.email_integration.email_subject' },
	{ key:'from', name: 'fs.ams.admin.alert_integration.email_integration.from' },
	{ key:'to', name: 'fs.ams.admin.alert_integration.email_integration.to' },
	{ key:'text_plain', name: 'fs.ams.admin.alert_integration.email_integration.text_plain' },
	{ key:'text', name: 'fs.ams.admin.alert_integration.email_integration.text' }
];

const DEFAULT_AGGREGATION_FIELDS = ['resource', 'metric_name'];

const DEFAULT_AGGREGATION_EMAIL_FIELDS =['subject'];

const CUSTOM_SOURCE_NAMES = {
	email: 'Email',
	webhook: 'Webhook'
}

const CUSTOM_SOURCE_TAGS = {
	email: 'EMAIL',
	webhook: 'API'
}

const HTTP_DEBUG_LOGS_SUCCESS_STATUS_CODES= ['unauthorised','bad_request'];

const PAYLOAD_CONFIG_STATUS = {
	SAVING: -1, // locally used in frontend
	WAITING: 1,
	RECEIVED: 2,
	SAVED: 3,
	BAD_REQUEST: 4,
	UNAUTHORIZED: 5
}

const PAYLOAD_CONFIG_ERROR_STATES = [PAYLOAD_CONFIG_STATUS.BAD_REQUEST, PAYLOAD_CONFIG_STATUS.UNAUTHORIZED];

const PAYLOAD_CONSUMPTION_MODES = {
	AUTO: 'auto',
	MANUAL: 'manual'
}

const PAYLOAD_MAPPING_NOTIFICATION = {
	CONNECT: 'connect',
	MAPPING_FORM_DIRTY: 'mapping_form_dirty',
	MAPPING_FORM_VALIDATION_STATUS: 'mapping_form_validation_status',
	OPEN_ADVANCED_SETTINGS: 'open_advanced_settings',
	UPDATE_PAYLOAD_LABELS: 'update_payload_labels',
	UPDATE_ADVANCED_SETTINGS: 'update_advanced_settings',
};

export {
	INTEGRATIONS_PER_PAGE,
	INTEGRATION_STATES,
	STEP_ROUTE_MAP,
	PAYLOAD_MAPPING_FIELDS_NEW,
	PAYLOAD_MAPPING_FIELDS_NEW_D42,
	ALERT_FIELDS_FOR_EMAIL,
	FIELD_MAPPING_VALIDATIONS,
	REOPEN_TIMINGS,
	REOPEN_INTERVAL_TYPES,
	REOPEN_INTERVAL_LIMITS,
	AUTH_INPUT_TYPE,
	ALERT_INTEGRATION_DETAILS_DYNAMIC_FORM,
	ALERT_AGGREGATION_FIELDS,
	ALERT_AGGREGATION_FIELDS_D42,
	ALERT_AGGREGATION_EMAIL_FIELDS,
	SAMPLE_EMAIL_PAYLOAD_FORM,
	EMAIL_COMPONENTS,
	DEFAULT_AGGREGATION_FIELDS,
	DEFAULT_AGGREGATION_EMAIL_FIELDS,
	CUSTOM_SOURCE_NAMES,
	CUSTOM_SOURCE_TAGS,
	HTTP_DEBUG_LOGS_SUCCESS_STATUS_CODES,
	AGGREGATION_INTERVAL_LIMITS,
	PAYLOAD_CONFIG_STATUS,
	PAYLOAD_CONSUMPTION_MODES,
	PAYLOAD_CONFIG_ERROR_STATES,
	PAYLOAD_MAPPING_NOTIFICATION
}

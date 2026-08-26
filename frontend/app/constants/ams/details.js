import ENV from 'freshservice/config/environment';
import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import { TICKET_PRIORITY_KEY_BY_VALUE } from 'freshservice/constants/ticket';

const LOG_TABLE_COLUMNS = [
	{
		labelKey      : 'fs.ams.list.severity',
		valuePath     : 'severity',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-ams/list/light-table-components/severity-cell-detail',
		cellClassNames: 'cell-alert-severity-item',
		classNames    : 'cell-alert-severity-header'
	},
	{
		labelKey      : 'fs.ams.details.occurrence_time',
		valuePath     : 'occurrenceTime',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-ams/list/light-table-components/date-cell',
		cellClassNames: 'cell-alert-date-item',
		classNames    : 'cell-alert-date-header'
	},
	{
		labelKey      : 'fs.ams.list.message',
		valuePath     : 'message',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-ams/list/light-table-components/message-cell',
		cellClassNames: 'cell-alert-message-item',
		classNames    : 'cell-alert-message-header'
	},
	{
		labelKey      : 'fs.ams.details.metric_value',
		valuePath     : 'metricValue',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-ams/list/light-table-components/message-cell',
		cellClassNames: 'cell-alert-value-item',
		classNames    : 'cell-alert-value-header'
	},
	{
		labelKey      : 'fs.ams.details.additional_info',
		valuePath     : 'additionalInfo',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-ams/list/light-table-components/print-json',
		cellClassNames: 'cell-alert-additional-info-item',
		classNames    : 'cell-alert-additional-info-header'
	}
];

const LOG_TABLE_COLUMNS_FOR_EMAIL =[
	{
		labelKey      : 'fs.ams.list.severity',
		valuePath     : 'severity',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-ams/list/light-table-components/severity-cell-detail',
		cellClassNames: 'cell-alert-severity-item',
		classNames    : 'cell-alert-severity-header'
	},
	{
		labelKey      : 'fs.ams.details.occurrence_time',
		valuePath     : 'occurrenceTime',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-ams/list/light-table-components/date-cell',
		cellClassNames: 'cell-alert-date-item',
		classNames    : 'cell-alert-date-header'
	},
	{
		labelKey      : 'fs.ams.list.message',
		valuePath     : 'message',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-ams/list/light-table-components/message-cell',
		cellClassNames: 'cell-alert-message-item',
		classNames    : 'cell-alert-message-header'
	},
	{
		labelKey      : 'fs.common.description',
		valuePath     : 'description',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-ams/list/light-table-components/description-cell',
		cellClassNames: 'cell-alert-description-item',
		classNames    : 'cell-alert-description-header'
	},
	{
		labelKey      : 'fs.ams.details.metric_value',
		valuePath     : 'metricValue',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-ams/list/light-table-components/message-cell',
		cellClassNames: 'cell-alert-value-item',
		classNames    : 'cell-alert-value-header'
	},
	{
		labelKey      : 'fs.ams.details.additional_info',
		valuePath     : 'additionalInfo',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-ams/list/light-table-components/print-json',
		cellClassNames: 'cell-alert-additional-info-item',
		classNames    : 'cell-alert-additional-info-header'
	}
]

const LOGS_PER_PAGE = 20;
const ACTIVITIES_PER_PAGE = 20;

const NEW_INCIDENT_FORM_SCHEMA = {
	formOptions: {
		name : 'alert-new-ticket-association-form',
		class: 'ember-form'
	},
	fields     : [
		{
			name        : 'subject',
			label       : 'fs.common.subject',
			placeholder : 'fs.common.placeholders.subject',
			inputType   : 'text-field',
			editable    : true,
			autocomplete: 'off',
			required    : true
		},
		{
			name        : 'description',
			label       : 'fs.common.description',
			placeholder : 'fs.common.placeholders.description',
			inputType   : 'textarea-field',
			editable    : true,
			autocomplete: 'off',
			required    : true,
			renderInPlace : true,
			fieldOptions: {
				richText: true,
				...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions
			}
		},
		{
			name           : 'priority',
			label          : 'fs.common.priority',
			optionValuePath: 'id',
			optionLabelPath: 'label',
			inputType      : 'power-select-field',
			editable       : true,
			renderInPlace  : true,
			getChoices     : []
		},
		{
			name           : 'tags',
			label          : 'fs.common.tags',
			placeholder    : 'fs.common.placeholders.tags',
			inputType      : 'auto-complete',
			editable       : true,
			required       : false,
			optionLabelPath: 'value',
			link           : `${ENV.APP.hostURL ? ENV.APP.hostURL : ''}/search/autocomplete/tags`,
			fieldOptions   : { multiple: true, creatable: true },
			renderInPlace  : true
		},
		{
			name            : 'groupId',
			label           : 'fs.common.group',
			inputType       : 'power-select-field',
			optionValuePath : 'id',
			optionLabelPath : 'label',
			editable        : true,
			renderInPlace   : true,
			getChoices     : []
		},
		{
			name           : 'status',
			label          : 'fs.common.status',
			placeholder    : 'fs.common.placeholders.status',
			optionValuePath: 'id',
			optionLabelPath: 'label',
			inputType      : 'power-select-field',
			editable       : true,
			required       : true,
			renderInPlace  : true,
			getChoices     : []
		},
	]
};

const ALERT_SEVERITY_VS_INC_PRIORITY_MAP = {
	'ok'      : TICKET_PRIORITY_KEY_BY_VALUE.LOW,        // 1
	'warning' : TICKET_PRIORITY_KEY_BY_VALUE.MEDIUM,     // 2
	'error'   : TICKET_PRIORITY_KEY_BY_VALUE.HIGH,       // 3
	'critical': TICKET_PRIORITY_KEY_BY_VALUE.URGENT      // 4
};

const SEVERITY_COLOR_MAP = {
	'ok'      : 'success',
	'error'   : 'warning',
	'warning' : 'info',
	'critical': 'error',
}

const ALERT_ACTIVITY_ACTOR_TYPES = { SYSTEM: 0, AGENT: 1, FREDDY: 101 }

const LOG_CELL_COMPONENTS_MAP = {
	severity: 'module-ams/list/light-table-components/severity-cell-detail',
	occurrence_time: 'module-ams/list/light-table-components/date-cell',
	additional_info: 'module-ams/list/light-table-components/print-json',
	description: 'module-ams/list/light-table-components/description-cell',
	custom_date_time: 'module-ams/list/light-table-components/date-cell',
	custom_url: 'module-ams/list/light-table-components/url-cell',
	custom_paragraph: 'module-ams/list/light-table-components/description-cell',
	payload: 'module-ams/list/light-table-components/payload-cell',
}

const LOG_DEFAULT_CELL_COMPONENT = 'module-ams/list/light-table-components/message-cell';

const ALERT_PROPERTY_COMPONENT_MAP = {
	default_tags: 'module-ams/details/alert-properties/field-types/tags',
	default_resource: 'module-ams/details/alert-properties/field-types/resource',
	default: 'module-ams/details/alert-properties/field-types/default',
	custom_url: 'module-ams/details/alert-properties/field-types/url-field',
};

const ALERT_FORM_FIELD_TYPES = {
	DATE_TIME: 7,
	URL: 10,
};

export {
	SEVERITY_COLOR_MAP,
	LOG_TABLE_COLUMNS,
	LOG_TABLE_COLUMNS_FOR_EMAIL,
	LOGS_PER_PAGE,
	ACTIVITIES_PER_PAGE,
	NEW_INCIDENT_FORM_SCHEMA,
	ALERT_SEVERITY_VS_INC_PRIORITY_MAP,
	ALERT_ACTIVITY_ACTOR_TYPES,
	LOG_CELL_COMPONENTS_MAP,
	LOG_DEFAULT_CELL_COMPONENT,
	ALERT_PROPERTY_COMPONENT_MAP,
	ALERT_FORM_FIELD_TYPES
}

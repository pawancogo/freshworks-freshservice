import { htmlSafe } from '@ember/template';
import { capitalize } from '@ember/string';
import { ALERT_SEVERITIES } from 'freshservice/constants/ams/common';
import {
	ALERT_AGGREGATION_EMAIL_FIELDS,
	ALERT_AGGREGATION_FIELDS,
	ALERT_AGGREGATION_FIELDS_D42,
} from 'freshservice/constants/ams/integration';

const PAYLOAD_MAPPING_ADDITIONAL_INFO_MAX = 10;
const PAYLOAD_MAPPING_TAGS_MAX = 5;

const REGEX_MATCH_GROUP_OPTIONS = (intl, payloadMap) => {
	let options = [];
	if(payloadMap.hasRegexError) {
		options = [];
	} else if(payloadMap.regexResult?.groups){
		options = Object.keys(payloadMap.regexResult.groups).map(groupName => {
			return {id: `{{${groupName}}}`, value: groupName, isGroup: true};
		});
	} else {
		const matchGroups = [
			{ id: '{{matchgroup1}}', value: intl.t('fs.ams.admin.mtool.edit.match_group', { index: 1 }), index: 1 },
			{ id: '{{matchgroup2}}', value: intl.t('fs.ams.admin.mtool.edit.match_group', { index: 2 }), index: 2 },
			{ id: '{{matchgroup3}}', value: intl.t('fs.ams.admin.mtool.edit.match_group', { index: 3 }), index: 3 },
			{ id: '{{matchgroup4}}', value: intl.t('fs.ams.admin.mtool.edit.match_group', { index: 4 }), index: 4 },
			{ id: '{{matchgroup5}}', value: intl.t('fs.ams.admin.mtool.edit.match_group', { index: 5 }), index: 5 },
		];
		options = payloadMap.matchGroupCount ? matchGroups.slice(0, payloadMap.matchGroupCount) : [];

		//TODO: Need to remove this code once frontend supports regex parsing
		if(!payloadMap.hasDirtyAttributes && payloadMap.template) {
			const option = options.find(({id}) => {
				return payloadMap.template === id;
			});
			if(!option) {
				const groupName = payloadMap.template;
				options = [{id: groupName, value: groupName?.replace('{{', '').replace('}}', ''), isGroup: true}];
			}
		}
	}
	return options;
};

const MONITORING_TOOLS_EDIT_FORM = {
	name: 'monitoring-tools-edit-form',
	formOptions: { reApplyValidations: true },
	showErrorMessage: true,
	fields: [],
	fieldNameToHintComponentMap: {
		alertAggregationFields: 'ui-components/form-fields/form-hint',
	},
};

const ACCORDION_RENDER_COMPONENT = (propertyName) => ({
	name: propertyName,
	fieldClass: 'payloadMappingsNew',
	inputType: 'render-component',
	fieldOptions: {
		componentPath:
			'admin/itom/alert-integrations/integrations/edit/form/accordion',
	},
	fields: [],
});

const EMAIL_REGEX_FIELDS = (fieldClass, intl, payloadMap) =>
	[{
		name: 'email-regex-fields',
		inputType: 'render-component',
		fieldClasses: 'regex-fields-container',
		fieldOptions: {
			componentPath: 'ui-components/empty-yield',
		},
		fields: [
	{
		name: 'source',
		fieldClass: fieldClass,
		label: intl.t('fs.ams.admin.mtool.edit.mapping.regex_field.email_field'),
		inputType: 'power-select-field',
		optionValuePath: 'id',
		optionLabelPath: 'label',
		editable: true,
		required: true,
		renderInPlace: true,
		getChoices: EMAIL_SOURCE_OPTIONS(intl),
		fieldClasses: 'field-source',
		fieldOptions: {
			allowClear: true
		},
	},
	{
		name: 'regex',
		fieldClass: fieldClass,
		label: intl.t('fs.ams.admin.mtool.edit.mapping.regex_field.regex_ex'),
		inputType: 'text-field',
		editable: true,
		required: true,
		autocomplete: 'off',
		fieldClasses: 'field-regex',
	},
	{
		name: 'template',
		fieldClass: fieldClass,
		label: intl.t('fs.ams.admin.mtool.edit.mapping.regex_field.match_group'),
		inputType: 'power-select-field',
		editable: true,
		required: true,
		renderInPlace: true,
		optionValuePath: 'id',
		optionLabelPath: 'value',
		getChoices: REGEX_MATCH_GROUP_OPTIONS(intl, payloadMap),
		fieldClasses: 'field-template',
	},
	{
		name: 'preview',
		fieldClass: fieldClass,
		inputType: 'render-component',
		fieldClasses: 'field-content-preview form-field',
		fieldOptions: {
			componentPath: 'admin/itom/alert-integrations/integrations/edit/form/preview',
		},
		fields:[]
	},
]
}];

const SEVERITY_LEVEL_MAPPING_FIELD = (intl) => {
	return ALERT_SEVERITIES.map((severity) => ({
		name: severity,
		label: htmlSafe(`<span class='fs-ams-alert-${severity}'><i class='tag'></i>${capitalize(severity)}</span>`),
		inputType: 'auto-complete',
		editable: true,
		required: false,
		renderInPlace: true,
		optionLabelPath: 'value',
		optionValuePath: 'value',
		fieldOptions: {
			multiple: true,
			allowCreateOnBlur: true,
			creatable: true,
			searchMessage: intl.t('fs.common.type_to_add'),
		},
	}));
};

const ADDITIONAL_INFO_ROW_FIELDS = (fieldClass, intl, payloadMap) => [
	{
		name: 'field_name',
		label: intl.t('fs.ams.admin.mtool.edit.mapping.regex_field.field_name'),
		inputType: 'text-field',
		required: true,
		editable: true,
		disableCamelize: true,
		fieldClasses: 'add-info-field-name',
		autocomplete: 'off'
	},
	{
		name: 'additional_info',
		inputType: 'render-component',
		disableCamelize: true,
		fieldClasses: '',
		fieldOptions: {
			componentPath: 'ui-components/empty-yield',
		},
		fields: [...EMAIL_REGEX_FIELDS(fieldClass, intl, payloadMap)],
	},
];

const ADDITIONAL_INFO_RENDER_COMPONENT = [
	{
		name: 'additional_info',
		fieldClass: 'payloadMappingsNew',
		disableCamelize: true,
		inputType: 'render-component',
		fieldClasses: 'add-info-render-comp',
		fieldOptions: {
			componentPath:
				'admin/itom/alert-integrations/integrations/edit/form/additional-info',
		},
		fields: [],
	},
];

const TAGS_RENDER_COMPONENT = [
	{
		name: 'tags',
		fieldClass: 'payloadMappingsNew',
		disableCamelize: true,
		inputType: 'render-component',
		fieldClasses: 'tags-render-comp',
		fieldOptions: {
			componentPath:
				'admin/itom/alert-integrations/integrations/edit/form/tags',
		},
		fields: [],
	},
];

const SEVERITY_MAPPINGS_RENDER_COMPONENT = (fieldClass, intl) => [
	{
		name: 'severity',
		fieldClass: 'payloadMappingsNew',
		inputType: 'render-component',
		fieldClasses: 'severity-mapping-fields',
		fieldOptions: {
			componentPath: 'ui-components/empty-yield',
		},
		fields: [
			{
				name: 'severity',
				fieldClass: 'payloadMappingsNew',
				inputType: 'static-rich-text-field',
				visible: true,
				label: htmlSafe(intl.t('fs.ams.admin.mtool.edit.severity_helper')),
				fieldClasses: 'severity-note',
			},
			{
				name: 'severityMappings',
				inputType: 'render-component',
				fieldClasses: 'severity-mapping-fields',
				fieldOptions: {
					componentPath: 'admin/itom/alert-integrations/integrations/edit/form/severity-mappings',
				},
			}
		],
	},
];

const ALERT_AGGREGATION_FORM_TITLE = (intl) => ({
	name: 'alertAggregationFieldsTitle',
	inputType: 'static-rich-text-field',
	visible: true,
	label: htmlSafe(
		`<h4 class="title-small bold">${intl.t(
			'fs.ams.admin.mtool.aggregation.title'
		)}</h4>`
	)
});

const ALERT_AGGREGATION_FORM_FIELD_BASE = (intl) => ({
	name: 'alertAggregationFields',
	label: intl.t('fs.ams.admin.mtool.aggregation.label'),
	inputType: 'multi-select-dropdown-field',
	optionValuePath: 'key',
	optionLabelPath: 'name',
	editable: true,
	required: true,
	renderInPlace: true,
	fieldClasses: 'field-aggregation',
	hint: intl.t('fs.ams.admin.mtool.aggregation.hint'),
});

const ALERT_AGGREGATION_FORM_FIELDS = (intl) => [
	ALERT_AGGREGATION_FORM_TITLE(intl),
	{
		...ALERT_AGGREGATION_FORM_FIELD_BASE(intl),
		getChoices: [
			...ALERT_AGGREGATION_EMAIL_FIELDS(intl),
			...ALERT_AGGREGATION_FIELDS(intl),
		],
	},
];

const ALERT_AGGREGATION_FORM_FIELDS_D42 = (intl) => [
	ALERT_AGGREGATION_FORM_TITLE(intl),
	{
		...ALERT_AGGREGATION_FORM_FIELD_BASE(intl),
		getChoices: [
			...ALERT_AGGREGATION_EMAIL_FIELDS(intl),
			...ALERT_AGGREGATION_FIELDS_D42(intl),
		],
	},
];

const EMAIL_MON_TOOL_FIELDS_MAP = {
	message: [],
	node: [],
	resource: [],
	metric_name: [],
	metric_value: [],
	severity: [ SEVERITY_MAPPINGS_RENDER_COMPONENT ],
	additional_info: [ADDITIONAL_INFO_RENDER_COMPONENT],
	tags: [TAGS_RENDER_COMPONENT]
};

const EMAIL_SOURCE_OPTIONS = (intl) => {
	return [
		{
			id: 'subject',
			label: intl.t('fs.ams.admin.mtool.edit.mapping.source.subject'),
			payloadKey: 'subject'
		},
		{
			id: 'from',
			label: intl.t('fs.ams.admin.mtool.edit.mapping.source.from'),
			payloadKey: 'from'
		},
		{
			id: 'text_plain',
			label: intl.t('fs.ams.admin.mtool.edit.mapping.source.text_plain'),
			payloadKey: 'body_text'
		},
		{
			id: 'text',
			label: intl.t('fs.ams.admin.mtool.edit.mapping.source.text'),
			payloadKey: 'body_html'
		},
	];
};

export {
	MONITORING_TOOLS_EDIT_FORM,
	ACCORDION_RENDER_COMPONENT,
	EMAIL_MON_TOOL_FIELDS_MAP,
	PAYLOAD_MAPPING_ADDITIONAL_INFO_MAX,
	PAYLOAD_MAPPING_TAGS_MAX,
	ALERT_AGGREGATION_FORM_FIELDS,
	ALERT_AGGREGATION_FORM_FIELDS_D42,
	ADDITIONAL_INFO_RENDER_COMPONENT,
	SEVERITY_LEVEL_MAPPING_FIELD,
	TAGS_RENDER_COMPONENT,
	REGEX_MATCH_GROUP_OPTIONS,
	ADDITIONAL_INFO_ROW_FIELDS,
	EMAIL_REGEX_FIELDS,
	EMAIL_SOURCE_OPTIONS
};

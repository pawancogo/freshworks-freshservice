const ALERT_RULE_FORM_TITLE = {
	name       : 'new-alert-rule-title',
	formOptions: { class: 'ember-form' },
	fields     : [
		{
			name        : 'name',
			label       : 'fs.ams.rules.form.label_for_name',
			placeholder : 'fs.ams.rules.form.placeholder_for_name',
			inputType   : 'text-field',
			editable    : true,
			required    : true,
			autocomplete: "off"
		},
		{
			name     : 'description',
			label    : 'fs.ams.rules.form.label_for_desc',
			placeholder : 'fs.ams.rules.form.placeholder_for_desc',
			inputType: 'textarea-field',
			editable : true
		}
	]
};

const SEVERITY_DROPDOWN_OPTIONS = ['warning', 'critical', 'error'];

const DEFAULT_INCIDENT_COND = {
	operator: 'contains',
	value   : null
};
const DEFAULT_INCIDENT_INCLUDE_COND = {
	operator: 'includes',
	value   : null
};

const ALERT_AUTOMATION_SETTINGS = {
	TOGGLE_AUTOMATION_SETTINGS: 'alert-automation-settings/toggle',
	FETCH_AUTOMATION_SETTINGS: 'alert-automation-settings'
};

const AUTOMATED_GROUPING = {
	TOGGLE_ALERT_INTELLIGENCE: 'alert-intelligence/toggle',
	FETCH_ALERT_INTELLIGENCE: 'alert-intelligence',
	FETCH_ALERT_INTELLIGENCE_INSIGHTS: 'ams/alert-intelligence/insights'
};

const CONDITION_INCLUDES_DROPDOWN_CHOICES = [
	{ value: 'includes', text: 'fs.ams.rules.form.includes' },
	{ value: 'does_not_includes', text: 'fs.ams.rules.form.does_not_includes' }
];

const CONDITION_CONTAINS_DROPDOWN_CHOICES = [
	{ value: 'contains', text: 'fs.ams.rules.form.contains' },
	{ value: 'not_contains', text: 'fs.ams.rules.form.does_not_contains' }
];

const CONDITION_DROPDOWN_CHOICES = [
	{ value: 'is', text: 'fs.ams.rules.form.is' },
	{ value: 'is_not', text: 'fs.ams.rules.form.is_not' },
	{ value: 'contains', text: 'fs.ams.rules.form.contains' },
	{ value: 'not_contains', text: 'fs.ams.rules.form.does_not_contains' }
];

const ALERT_RULE_INCIDENT_FORM = {
	key               : 'property',
	fieldChoices      : [
		{ value: 'resource', text: 'fs.ams.attrs.resource', defaultValue: DEFAULT_INCIDENT_COND, operators:CONDITION_DROPDOWN_CHOICES },
		{ value: 'severity', text: 'fs.ams.list.severity', defaultValue: { operator: 'nested' }, operators:SEVERITY_DROPDOWN_OPTIONS},
		{ value: 'metric_name', text: 'fs.ams.attrs.metric_name', defaultValue: DEFAULT_INCIDENT_COND, operators:CONDITION_DROPDOWN_CHOICES},
		{ value: 'alert_tag', text: 'fs.ams.attrs.alert_tags', defaultValue: DEFAULT_INCIDENT_COND, operators:CONDITION_DROPDOWN_CHOICES},
		{ value: 'message', text: 'fs.ams.list.message', defaultValue: DEFAULT_INCIDENT_COND, operators:CONDITION_CONTAINS_DROPDOWN_CHOICES},
		{ value: 'integration_name', text: 'fs.ams.admin.integration.form.label_for_name', defaultValue: DEFAULT_INCIDENT_INCLUDE_COND, operators:CONDITION_INCLUDES_DROPDOWN_CHOICES},
		{ value: 'additional_info', text: 'fs.ams.attrs.additional_info', defaultValue: DEFAULT_INCIDENT_COND, operators:CONDITION_DROPDOWN_CHOICES},
		{ value: 'service_name', text: 'fs.ams.attrs.services', defaultValue: DEFAULT_INCIDENT_INCLUDE_COND, operators: CONDITION_INCLUDES_DROPDOWN_CHOICES }
	],
	dependentComponent: {
		resource       : 'admin/itom/incident-rules/condition',
		metric_name    : 'admin/itom/incident-rules/condition',
		alert_tag      : 'admin/itom/incident-rules/condition',
		additional_info: 'admin/itom/incident-rules/additional-info',
		severity       : 'admin/itom/incident-rules/severity',
		integration_name: 'admin/itom/incident-rules/condition',
		message       : 'admin/itom/incident-rules/condition',
		service_name  : 'admin/itom/incident-rules/service',
	}
};

const ALERT_RULE_INCIDENT_FORM_D42 = {
	...ALERT_RULE_INCIDENT_FORM,
	fieldChoices: [
		{ ...ALERT_RULE_INCIDENT_FORM.fieldChoices[0], text: 'fs.common.placeholder.modules.alert.alert_resource' },
		...ALERT_RULE_INCIDENT_FORM.fieldChoices.slice(1)
	]
};

const AMS_TICKET_TYPES = {
	MAJOR_INCIDENT: 8,
	INCIDENT: 5
}

const ALERT_RULE_ACTION_CHOICES = {
	fieldChoices	: [
		{ value: 'alerts', text: 'fs.ams.rules.form.mark_alert_as_resolved'},
		{ value: 'incidents', text: 'fs.ams.rules.form.create_incident'},
		{ value: 'major_incident', text: 'fs.ams.rules.form.create_major_incident'}
	],
	defaultChoice : 'incidents'
}

const ALERT_RULE_ACTION_CHOICES_OLD = {
	fieldChoices	: [
		{ value: 'alerts', text: 'fs.ams.rules.form.mark_alert_as_resolved'},
		{ value: 'incidents', text: 'fs.ams.rules.form.actions.incidents.title'},
	],
	defaultChoice : 'incidents'
};

const ALERT_RULE_ACTION_INCIDENT_FORM = {
	fieldChoices: [
		{ value: 'priority', text: 'fs.ams.rules.form.actions.incidents.set_field_as', defaultValue: null, group: 1, isSelected: false},
		{ value: 'impact', text: 'fs.ams.rules.form.actions.incidents.set_field_as', defaultValue: null, group: 1, isSelected: false},
		{ value: 'urgency', text: 'fs.ams.rules.form.actions.incidents.set_field_as', defaultValue: null, group: 1, isSelected: false},
		{ value: 'status', text: 'fs.ams.rules.form.actions.incidents.set_field_as', defaultValue: null, group: 1, isSelected: false},
		{ value: 'department', text: 'fs.ams.rules.form.actions.incidents.set_field_as', defaultValue: null, group: 1, isSelected: false},
		{ value: 'category', text: 'fs.ams.rules.form.actions.incidents.set_field_as', defaultValue: null, group: 1, isSelected: false, nested_fields: [
			{ value: 'sub_category', text: '', defaultValue: null},
			{ value: 'item_category', text: '', defaultValue: null}
		]},
		{ value: 'subject', text: 'fs.ams.rules.form.actions.incidents.add_field', defaultValue: "", group: 2, isSelected: false},
    { value: 'note', text: 'fs.ams.rules.form.actions.incidents.add_note', defaultValue: "", group: 2, isSelected: false},
    { value: 'tags', text: 'fs.ams.rules.form.actions.incidents.add_tag', defaultValue: [], group: 2, isSelected: false},
		{ value: 'group', text: 'fs.ams.rules.form.actions.incidents.assign_to_field',defaultValue: null, group: 4, isSelected: false},
	],
	dependentComponent: {
		subject     : 'admin/itom/alert-actions/incidents/subject',
		group 			: 'admin/itom/alert-actions/incidents/group',
		note      	: 'admin/itom/alert-actions/incidents/note',
		tags				: 'admin/itom/alert-actions/incidents/tags',
		priority		: 'admin/itom/alert-actions/incidents/select-option',
		impact			: 'admin/itom/alert-actions/incidents/select-option',
		urgency			: 'admin/itom/alert-actions/incidents/select-option',
		status			: 'admin/itom/alert-actions/incidents/select-option',
		department	: 'admin/itom/alert-actions/incidents/department',
		category		: 'admin/itom/alert-actions/incidents/category',
	}
}

const TICKET_FORM_FIELDS_CUSTOMER_PARTICULAR = ["impact", "urgency", "category"];

const DEFAULT_SEVERITY_VALUE = [
	{ property: 'severity', operator: 'is' },
	{ property: 'severity_conditional', operator: 'consecutive', value: "1" }
];

const ALERT_RULES_PER_PAGE = 50; // as per with backend

const FREDDY_INSIGHTS_DEMO = {
	videoUrl: "https://fast.wistia.net/embed/iframe/xcht66cwcc?rel=0&autoplay=1",
	imageUrl: "/a/assets/images/freddy/freddy_insights_benefits.svg"
};

const DELAY_TIMER_LIMITS = {
	MIN: 0,
	DEFAULT: 0,
	MAX: 60
};
const ALERT_RULE_CONDITION_CHOICES = (intl) => ([
	{ label: intl.t('fs.common.all').toUpperCase(), value: 'all' },
	{ label: intl.t('fs.common.any').toUpperCase(), value: 'any' }
])

export {
	ALERT_RULE_FORM_TITLE,
	ALERT_RULE_INCIDENT_FORM,
	ALERT_RULE_INCIDENT_FORM_D42,
	DEFAULT_SEVERITY_VALUE,
	ALERT_RULES_PER_PAGE,
	ALERT_RULE_ACTION_INCIDENT_FORM,
	AMS_TICKET_TYPES,
	ALERT_RULE_ACTION_CHOICES,
	ALERT_RULE_ACTION_CHOICES_OLD,
	TICKET_FORM_FIELDS_CUSTOMER_PARTICULAR,
	ALERT_AUTOMATION_SETTINGS,
	AUTOMATED_GROUPING,
	FREDDY_INSIGHTS_DEMO,
	DELAY_TIMER_LIMITS,
	ALERT_RULE_CONDITION_CHOICES
};

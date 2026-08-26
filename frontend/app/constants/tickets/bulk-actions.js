const DEFAULT_SOURCE = "default_source";
const DEFAULT_STATUS = "default_status";
const DEFAULT_URGENCY = "default_urgency";
const DEFAULT_IMPACT = "default_impact";
const DEFAULT_PRIORITY = "default_priority";
const DEFAULT_GROUP = "default_group";
const DEFAULT_AGENT = "default_agent";
const DEFAULT_DEPARTMENT = "default_department";
const DEFAULT_CATEGORY = "default_category";
const CUSTOM_DROPDOWN = "custom_dropdown";
const CUSTOM_MULTI_SELECT_DROPDOWN = "custom_multi_select_dropdown";
const NESTED_FIELD = "nested_field";
const DEFAULT_TAGS = "default_tags";
const CUSTOM_LOOKUP = "custom_lookup";
const CUSTOM_MULTI_LOOKUP = "custom_multi_lookup";
const CUSTOM_TEXT = "custom_text";
const CUSTOM_PARAGRAPH = "custom_paragraph";

const TAG_FIELD = {
	name: "tags",
	label: "fs.common.tags",
	fieldType: "default_tags",
};
const RESPONDER_ID = "responder_id";
const GROUP_ID = "group_id";

const BULK_ACTION_INT_FIELDS = [
	"source",
	"status",
	"urgency",
	"impact",
	"priority",
	"responder_id",
	"group_id",
	"department_id",
	"owner_id",	//	responder_id (agent key) for tasks
];

const BULK_ACTIONS_DEFAULT_FIELDS = {
	[DEFAULT_SOURCE]: "power-select-field",
	[DEFAULT_STATUS]: "power-select-field",
	[DEFAULT_URGENCY]: "power-select-field",
	[DEFAULT_IMPACT]: "power-select-field",
	[DEFAULT_PRIORITY]: "power-select-field",
	[DEFAULT_GROUP]: "power-select-field",
	[DEFAULT_AGENT]: "power-select-field",
	[DEFAULT_DEPARTMENT]: "power-select-field",
	[DEFAULT_CATEGORY]: "power-select-dependent-field",
	[DEFAULT_TAGS]: "auto-complete",
};

const BULK_ACTIONS_CUSTOM_FIELDS = {
	[CUSTOM_DROPDOWN]: "power-select-field",
	[CUSTOM_MULTI_SELECT_DROPDOWN]: "multi-select-dropdown-field",
	[NESTED_FIELD]: "power-select-dependent-field",
	[CUSTOM_LOOKUP]: "auto-complete",
	[CUSTOM_MULTI_LOOKUP]: "auto-complete"
};

const BULK_ACTIONS_CUSTOM_TEXT_FIELDS = {
	[CUSTOM_TEXT]: "text-field",
	[CUSTOM_PARAGRAPH]: "textarea-field"
};

const BULK_ACTIONS_ALL_CUSTOM_FIELDS = {
	...BULK_ACTIONS_CUSTOM_FIELDS,
	...BULK_ACTIONS_CUSTOM_TEXT_FIELDS
};

const BULK_DEPENDENT_FIELD_CONFIG = {
	isDependentField: true,
	optionValuePath: "value",
	nestedFieldLevelOne: {
		fieldClasses: "bulk-dependent-field",
		fieldOptions: { allowClear: false }
	},
	nestedFieldLevelTwo: {
		fieldClasses: "nested-field-1"
	},
	nestedFieldLevelThree: {
		fieldClasses: "nested-field-2"
	}
};

const DEPARTMENT_CONFIG = {
	link: "/search/autocomplete/departments",
	optionTargetPath: "results",
	optionLabelPath: "value",
	fieldOptions: {
		multiple: false,
		creatable: false,
	},
};

const BULK_FIELD_CUSTOM_CONFIG = {
	[DEFAULT_DEPARTMENT]: DEPARTMENT_CONFIG,
	[DEFAULT_TAGS]: {
		fieldOptions: {
			multiple: true,
			creatable: true,
		},
	},
	[CUSTOM_MULTI_SELECT_DROPDOWN]: { 
		optionValuePath: "value",
		fieldOptions: { allowClear: false }
	},
	[CUSTOM_DROPDOWN]: { 
		optionValuePath: "value",
		fieldOptions: { allowClear: false }
	},
	[DEFAULT_GROUP]: { 
		fieldClasses: "bulk-group-field",
		fieldOptions: { allowClear: false }
	},
	[DEFAULT_AGENT]: {
		setAgentDefaultValues: true,
		fieldClasses: "bulk-agent-field",
		fieldOptions: { allowClear: false }
	},
	[DEFAULT_CATEGORY]: BULK_DEPENDENT_FIELD_CONFIG,
	[NESTED_FIELD]: BULK_DEPENDENT_FIELD_CONFIG,
	[DEFAULT_SOURCE]: { fieldOptions: { allowClear: false } },
	[DEFAULT_STATUS]: { fieldOptions: { allowClear: false } },
	[DEFAULT_URGENCY]: { fieldOptions: { allowClear: false } },
	[DEFAULT_IMPACT]: { fieldOptions: { allowClear: false } },
	[DEFAULT_PRIORITY]: { fieldOptions: { allowClear: false } },
	[CUSTOM_LOOKUP]: {
		optionLabelPath: "value",
		fieldOptions: { multiple: false, creatable: false }
	},
	[CUSTOM_MULTI_LOOKUP]: {
		optionLabelPath: "value",
		fieldOptions: { multiple: true, creatable: false }
	}
};

const BULK_ACTIONS_DEFAULT_FIELDS_ORDER = {
	[DEFAULT_PRIORITY]: 0,
	[DEFAULT_STATUS]: 1,
	[DEFAULT_IMPACT]: 2,
	[DEFAULT_URGENCY]: 3,
	[DEFAULT_GROUP]: 4,
	[DEFAULT_AGENT]: 5
};

const EVENT_INSERT_CANNED_RESPONSE = 'insertCannedResponse';
const MAX_RECENT_CANNED_RESPONSE = 8;
const CANNED_RESPONSE_FOLDERS_PER_PAGE = 100;
const ABILITIES_TO_PERFORM_BULK_ACTIONS = [
	'edit_ticket_properties', 'merge_or_split_ticket',
	'reply_ticket', 'delete_ticket', 'move_tickets'
];

export {
	TAG_FIELD,
	GROUP_ID,
	RESPONDER_ID,
	BULK_ACTION_INT_FIELDS,
	BULK_ACTIONS_DEFAULT_FIELDS,
	BULK_ACTIONS_CUSTOM_FIELDS,
	BULK_FIELD_CUSTOM_CONFIG,
	BULK_ACTIONS_DEFAULT_FIELDS_ORDER,
	DEFAULT_AGENT,
	DEFAULT_GROUP,
	DEFAULT_SOURCE,
	EVENT_INSERT_CANNED_RESPONSE,
	MAX_RECENT_CANNED_RESPONSE,
	CANNED_RESPONSE_FOLDERS_PER_PAGE,
	ABILITIES_TO_PERFORM_BULK_ACTIONS,
	BULK_ACTIONS_ALL_CUSTOM_FIELDS
};

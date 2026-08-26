import { uuid } from 'freshservice/helpers/uuid';


const MOVE_FORM_PREFIX =`mvf_${uuid()}--`; // Must be unique. mvf - stands for move form field

const BUSINESS_RULES_URL = ({
	moduleType,
	cfNamePrefix,
	formType = 'new_form',
	itemId = null,
	reqId = '',
	reqForId = '',
	userType = null,
	moduleId = '',
	workspaceId,
	ruleFilters = { filter_by_default_form_action: true }
}) => {
	let url;
	const itilUrlModules = ['problem', ...BR_TASK_MODULES];
	const MOVE_BR_SUPPORTED_MODULES = ['ticket', 'change', 'problem'];
	const wsPrefix = workspaceId ? `ws/${workspaceId}/` : '';

	if (itilUrlModules.includes(moduleType)) {
		userType = userType ?? 'agent';
		url = `itil-business-rule/${wsPrefix}${moduleType}/configs/executor-configs?`;
	} else {
		window.strategyUtils?.registerStrategy('BR_INCLUDE_WORKSPACE', {
			msp: true,
			itsm: false
		});

		const includeWorkspace = window.strategyUtils?.getStrategy('BR_INCLUDE_WORKSPACE') ?? false;
		url = `${wsPrefix}business_rules?ember_api=true&module_type=${moduleType}&item_id=${itemId}&requester=${reqId}&requested_for=${reqForId}&include_workspace=${includeWorkspace}&`;
	}
	
	if (window.ACCOUNT_ATTRIBUTES?.bootstrap?.mode !== 'msp' && MOVE_BR_SUPPORTED_MODULES.includes(moduleType)) {
		Object.keys(ruleFilters).forEach(filterKey => {
			url += `${filterKey}=${ruleFilters[filterKey]}&`;
		})
	}
	return url + `form_type=${formType}&user_type=${userType}&module_id=${moduleId}&cf_name_prefix=${cfNamePrefix}`;
};

const BUSINESS_RULES_USER_URL = '/users/evaluate_br_conditions';

const required = false, editable = true, hidden = false, inValid = false;

/**
 * Additional fields, which are not covered at module-form-fields (eg. module ticket)
 */
const nonFormSchemaFields = {
	attachment_ids: {
		name: 'attachments', required, editable, hidden, inValid,

		// EquivalentAttrs are those whose value can also be checked on the modelSchema (along with `modelSchema.attachments`) for BR value presence
		equivalentAttrs: ['sharedAttachmentIds', 'cloudFiles', 'cloudAttachments']
	},
	config_item_ids: { name: 'assets', required, editable, hidden, inValid },
	tasks: { name: 'tasks', required, editable, hidden, inValid },
	approval_request: { name: 'approval_request', required, editable, hidden, inValid },
	bundle_item: { name: 'bundle_item', required, editable, hidden, inValid },
	move_entity_ws: { name: 'move_entity_ws', editable, hidden },
	// required/invalid are irrelevant and a default hidden state should not be present for the below nonSchema fields
	add_child_ticket: { name: 'add_child_ticket', editable },
	add_service_item: { name: 'add_service_item', editable },
	edit_service_item: { name: 'edit_service_item', editable },
	add_task: { name: 'add_task', editable },
	edit_task: { name: 'edit_task', editable },
	delete_task: { name: 'delete_task', editable },
	// required/invalid/editable should not be present for below field
	fulfill_request: { name: 'fulfill_request', hidden },
	workspace_id: { name: 'workspace_id', category: 'move_workspace', notAllowed: true }
};

/**
 * Map for non schema field names to their corresponding change listeners
 */
const nonFormFieldStateChangeMap = {
	add_child_ticket: 'brChildTicketStateChanged',
	add_service_item: 'brAddSIStateChanged',
	edit_service_item: 'brEditSIStateChanged',
	move_entity_ws: 'brMoveEntityWsStateChanged',
	add_task: 'brTaskStateChanged',
	edit_task: 'brTaskStateChanged',
	delete_task: 'brTaskStateChanged',
};

const dateFieldTypes = ['date', 'date-time-split-field', 'date-field', 'datetime-field', 'custom_date'];
const ALL_DATE_FIELDS_SCHEMA_TYPES = [
	1007
];

/**
 * custom field name prefix config contains prefix of formSchema fields, module fields
 * 
 * Tickets/Changes/Problems use 'customFields' (plural) - model has @attr('raw') customFields
 * Tasks use 'customField' (singular) - model has @fragment(...) customField
 */
const _cfNamePrefix = { formSchema: 'customFields.', fieldName: 'cf_' };
const _taskCfNamePrefix = { formSchema: 'customField.', fieldName: 'cf_' };

const customFieldNamePrefix = {
	ticket: _cfNamePrefix,
	change: _cfNamePrefix,
	problem: _cfNamePrefix,
	service_request: _cfNamePrefix,
	ticket_task: _taskCfNamePrefix,
	change_task: _taskCfNamePrefix,
	problem_task: _taskCfNamePrefix
};

/**
 * custom field naming map contains form field name as key and modulefields field name as value
 * based on customFieldNamePrefix
 */
const customFieldModuleFieldsNameMap = {};

const originalFieldsNameMap = {
	ticket: {
		type: 'ticket_type'
	}
}

/**
 * field naming map
 *
 * 1) evaluate_on 'system' (BR condition.name => accountData.portal property)
 * 2) fetch module fields (formSchema field.name => module-fields field.name )
 * 2) fetch formSchema field (BR action.name => formSchema field.name)
 */
const namingMap = {
	evaluateOnSystem: {
		'portal': 'id'
	},
	moduleFields: {
		'department_id': 'department',
		'responder_id': 'agent'
	},
	formSchemaFields: {
		'description_html': 'description',
		'ticket_type': 'type',
		
		// field name from rule response comes as owner_id but it is mapped to responder_id already, so following it for move form as well
		[`${MOVE_FORM_PREFIX}owner_id`]: `${MOVE_FORM_PREFIX}responder_id`
	},
	moveWorkspace: {
		moduleFields: {
			'group_id': 'group'
		}
	},
	ticket: {
		moduleFields: {
			'group_id': 'group'
		},
		formSchemaFields: {
			'owner_id': 'responder_id'
		}
	},
	change: {
		moduleFields: {
			'group_id': 'group'
		},
		formSchemaFields: {
			'owner_id': 'responder_id'
		}
	},
	problem: {
		moduleFields: {
			'group_id': 'group'
		},
		formSchemaFields: {
			'owner_id': 'responder_id'
		}
	},
	current_entity: {
		formSchemaFields: {
			'requested_catalog_items': 'requestedItems'
		}
	},
	service_request: {
		formSchemaFields: {
			'location_id': 'locationId',
			'from_date': 'fromDate',
			'to_date': 'toDate'
		}
	}
};

const relationShipMap = {
	'requestedItems': (model) => model.get('requestedItems')?.toArray().map(reqItem => reqItem.item.id)
}

const BR_REVERSE_STATES = {
	'mandate': 'unmandate',
	'unmandate': 'mandate',
	'show': 'hide',
	'hide': 'show',
	'enable': 'disable',
	'disable': 'enable',
	'populate': 'remove',
	'remove': 'populate'
};

const BR_TASK_MODULES = ['ticket_task', 'change_task', 'problem_task'];

const GROUP_FIELD_NAMES = ['default_group', 'group_id'];
const OWNER_FIELD_NAMES = ['default_agent', 'owner_id'];

const GROUP_CHOICE_VALUE_PATH = {
	ticket_task: 'name',
	change_task: 'name',
	problem_task: 'name'
};

const OWNER_CHOICE_VALUE_PATH = {
	ticket_task: 'displayName',
	change_task: 'displayName',
	problem_task: 'displayName'
};

const getBRSupportedModules = (currentAccount) => {
	const supportedModules = ['ticket', 'change'];

	if (currentAccount.hasTempFeature('itsm_problem_business_rule')) {
		supportedModules.push('problem');
	}

	if (currentAccount.hasTempFeature('itsm_task_business_rule')) {
		supportedModules.push(...BR_TASK_MODULES);
	}

	return supportedModules;
};

const CURRENT_USER_EVALUATE_ON = 'current_user';

const BR_DEFAULT_FIELD_STATE = {
	editable: true,
	hidden: false
};

const MOVE_BR_SUPPORTED_MODULES = ['ticket', 'change', 'problem'];




export {
	BUSINESS_RULES_URL,
	BUSINESS_RULES_USER_URL,
	nonFormSchemaFields,
	dateFieldTypes,
	customFieldModuleFieldsNameMap,
	customFieldNamePrefix,
	originalFieldsNameMap,
	namingMap,
	relationShipMap,
	getBRSupportedModules,
	nonFormFieldStateChangeMap,
	BR_REVERSE_STATES,
	CURRENT_USER_EVALUATE_ON,
	MOVE_FORM_PREFIX,
	BR_DEFAULT_FIELD_STATE,
	MOVE_BR_SUPPORTED_MODULES,
	BR_TASK_MODULES,
	GROUP_FIELD_NAMES,
	OWNER_FIELD_NAMES,
	GROUP_CHOICE_VALUE_PATH,
	OWNER_CHOICE_VALUE_PATH,
	ALL_DATE_FIELDS_SCHEMA_TYPES
}
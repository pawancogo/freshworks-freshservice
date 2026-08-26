const ITEM_TYPE_MAPPING = {
	1: 'permanent',
	2: 'loaner',
	101: 'software',
	102: 'document'
};

const TRIGGER_FIELDS_FOR_SLOT = ['fromDate', 'toDate', 'locationId'];

const ITEM_TYPE_MAPPING_KEY_BY_VALUE = Object.keys(ITEM_TYPE_MAPPING).reduce(
	(acc, value) => {
		acc[ITEM_TYPE_MAPPING[value].toUpperCase()] = +value;
		return acc;
	},
	{}
);

const SR_REQUESTED_ITEM_URL =  `{host}/tickets/{id}/requested_items`;
const SR_REQUESTED_ITEM_SHOW_URL = `tickets/{srId}/requested_items/{reqItemId}`;
const SR_CUSTOM_ATTACHMENT_FIELDS_URL = `tickets/{srId}/requested_items/{reqItemId}/custom-attachment-fields`;
const FULFILL_ASSET_REQUEST_URL	=	'assets?filter_type=fulfill_filter';
const SOFTWARE_SEARCH_URL = `{host}/applications?filter=managed`;
const LICENSE_FETCH_URL = `applications/{id}/licenses?only_available=true&per_page=100`;
const SR_REQUESTED_ITEM_STAGE_UPDATE_URL = `tickets/{srId}/requested_items/{reqItemId}/update_stage`;
const TASK_MANAGEMENT_CHECKLIST_URL = `task-management/checklists/{checklistId}`;

/** Checklist evaluation status for requested items. 0 and 2 = no checklist to show; 1 = pending RTS; 3 = matched, show checklist. */
const CHECKLIST_STATUS = {
	NO_CHECKLIST: "no_checklist",
	PENDING: "rule_evaluation_pending",
	NO_CHECKLIST_MATCHED: "no_checklist_matched",
	CHECKLIST_MATCHED: "checklist_matched",
};
const REQ_LOOKUP_URL = `ext_lookup_search/index?include_agents=true&query=`;
const USER_FIELDS_INFO_URL = `users/{userId}/my_info`;
const FORMULA_EVALUATION_URL = `ws/{workspaceId}/expression-evaluation/evaluate?suppress_errors=true`;

const FULFILL_ASSET_PER_PAGE	 = 30;

const REQ_ID_ATTRS = ['custom_number', 'default_reporting_manager', 'default_location_id'];

const REQUESTED_ITEM_STAGE = [
	[1, 'REQUESTED', 'fs.tickets.assets.requested'],
	[2, 'DELIVERED', 'fs.tickets.assets.delivered'],
	[3, 'CANCELLED', 'fs.tickets.assets.cancelled'],
	[4, 'FULFILLED', 'fs.tickets.assets.fulfilled'],
	[5, 'PARTIALLY_FULFILLED', 'fs.tickets.assets.partially_fulfilled'],
];

const LOANER_REQUESTED_ITEM_STAGE = [
	[1, 'REQUESTED', 'fs.tickets.assets.requested'],
	[2, 'RESERVED', 'fs.tickets.assets.reserved'],
	[3, 'DELIVERED', 'fs.tickets.assets.delivered'],
	[4, 'CANCELLED', 'fs.tickets.assets.cancelled'],
	[5, 'RETURNED', 'fs.tickets.assets.returned']
];

const ASSET_FULFILLMENT_FORM_FIELDS = {
	 "assetState": 1,
	 "departmentId": null,
	 "departmentName": null,
	 "userId": null,
	 "userName": null,
	 "assignedOn": null,
	 "stage": 4,
	 "displayId": null
}

const SOFTWARE_FULFILLMENT_FORM_FIELDS = {
	"software": null,
	"license": null,
	"stage": 4,	//Fulfilled
}
// { 'REQUESTED': 1, 'DELIVERED': 2, 'CANCELLED': 3, 'FULFILLED': 4, 'PARTIALLY_FULFILLED': 5  }
const REQUESTED_ITEM_STAGE_KEY_BY_VALUE = REQUESTED_ITEM_STAGE.reduce((acc, arr) => {
	acc[arr[1]] = arr[0];
	return acc;
}, {});

// { 'REQUESTED': 1, 'RESERVED': 2, 'DELIVERED': 3, 'CANCELLED': 4, 'RETURNED': 5  }
const LOANER_REQUESTED_ITEM_STAGE_KEY_BY_VALUE = LOANER_REQUESTED_ITEM_STAGE.reduce((acc, arr) => {
	acc[arr[1]] = arr[0];
	return acc;
}, {});

const REQUESTED_ITEM_STAGE_OPTIONS = REQUESTED_ITEM_STAGE.map((stage) => {
	return { id: stage[0], name: stage[2] };
});

const LOANER_REQUESTED_ITEM_STAGE_OPTIONS = LOANER_REQUESTED_ITEM_STAGE.map((stage) => {
	return { id: stage[0], name: stage[2] };
});

// For SR items of type document we only need requested/fulfilled/canceled
const DOCUMENT_REQUESTED_ITEM_STAGE_OPTIONS = [
	{ id: 1, name: 'fs.tickets.assets.requested' },
	{ id: 4, name: 'fs.tickets.assets.fulfilled' },
	{ id: 3, name: 'fs.common.canceled' },
];

// { 1: 'REQUESTED', 2: 'DELIVERED', 3: 'CANCELLED', 4: 'FULFILLED', 5: 'PARTIALLY_FULFILLED' }
const REQUESTED_ITEM_STAGE_VALUE_BY_KEY = REQUESTED_ITEM_STAGE.reduce((acc, arr) => {
	acc[arr[0]] = arr[1];
	return acc;
}, {});

const MIN_RECORDS_FOR_FULLPAGE_LOAD = 2000;

// The keywords present as name in the custom field which should be sanitized
const KEYWORDS = {
	PREFIX: 'sr_',
	BR_REPLACE_FROM_1: 'customField.cf_',
	BR_REPLACE_FROM_2: 'customField.',
	BR_REPLACE_TO_1: 'customField.cf_sr_',
	BR_REPLACE_TO_2: 'customField.sr_',
};

// Formula field configuration paths for expression details in fieldOptions
const FORMULA_EXPRESSION_META = 'fieldOptions.expression_details.ui_expr';
const FORMULA_EXPRESSION_DETAILS_META = 'fieldOptions.expression_details';

export {
	SR_REQUESTED_ITEM_URL,
	SR_REQUESTED_ITEM_SHOW_URL,
	SR_CUSTOM_ATTACHMENT_FIELDS_URL,
	SR_REQUESTED_ITEM_STAGE_UPDATE_URL,
	TASK_MANAGEMENT_CHECKLIST_URL,
	CHECKLIST_STATUS,
	REQ_LOOKUP_URL,
	USER_FIELDS_INFO_URL,
	FORMULA_EVALUATION_URL,
	REQ_ID_ATTRS,
	ITEM_TYPE_MAPPING,
	ITEM_TYPE_MAPPING_KEY_BY_VALUE,
	REQUESTED_ITEM_STAGE,
	REQUESTED_ITEM_STAGE_KEY_BY_VALUE,
	FULFILL_ASSET_REQUEST_URL,
	ASSET_FULFILLMENT_FORM_FIELDS,
	FULFILL_ASSET_PER_PAGE,
	SOFTWARE_FULFILLMENT_FORM_FIELDS,
	SOFTWARE_SEARCH_URL,
	LICENSE_FETCH_URL,
	LOANER_REQUESTED_ITEM_STAGE,
	LOANER_REQUESTED_ITEM_STAGE_KEY_BY_VALUE,
	REQUESTED_ITEM_STAGE_OPTIONS,
	LOANER_REQUESTED_ITEM_STAGE_OPTIONS,
	REQUESTED_ITEM_STAGE_VALUE_BY_KEY,
	DOCUMENT_REQUESTED_ITEM_STAGE_OPTIONS,
	TRIGGER_FIELDS_FOR_SLOT,
	MIN_RECORDS_FOR_FULLPAGE_LOAD,
	KEYWORDS,
	FORMULA_EXPRESSION_META,
	FORMULA_EXPRESSION_DETAILS_META
};


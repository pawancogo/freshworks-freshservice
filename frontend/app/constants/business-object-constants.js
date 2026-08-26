// Few constants of FIELD_TYPES are dynamically updated in init method of Field Tiles component
const FIELD_TYPES = {
	'TEXT': {
		type: 'text',
		selected: false,
		hasSubFields: false,
		field: 'text',
		visible: true
	},
	'PARAGRAPH': {
		type: 'paragraph',
		selected: false,
		hasSubFields: false,
		field: 'paragraph',
		filterable: false,
		visible: true
	},
	'NUMBER': {
		type: 'numbers',
		selected: false,
		hasSubFields: false,
		field: 'number',
		visible: true
	},
	'RELATIONSHIP': {
		hasSubFields: true,
		visible: true,
		subFields: {
			1: {
				type: 'lookup',
				selected: false,
				hasSubFields: true,
				fieldType: 1,
			}
		}
	},
	// Dropdown is added here with hasSubFields: false, dynamically setting to true if the Key from API is DROPDOWN
	'DROPDOWN': {
		hasSubFields: true,
		visible: true,
		subFields: {
			2: {
				type: 'dropdown',
				hasSubFields: false,
				selected: false,
				fieldType: 2
			},
		}
	},
	'AUTO_COMPLETE': {
		hasSubFields: true,
		visible: true,
		subFields: {
			// subField 1 is required for flag ('co_lookup_field_type') disabled scenarios
			1: {
				type: 'lookup',
				selected: false,
				hasSubFields: true,
				fieldType: 1,
			},
			2: {
				type: 'dropdown',
				hasSubFields: true,
				selected: false,
				fieldType: 2
			},
			3: {
				type: 'dropdown',
				dependent: true,
				label: 'dependent',
				key: 'SECTION'
			},
			4: {
				type: 'dropdown',
				dependent: true,
				label: 'dependent',
				key: 'SECTION'
			}
		}
	},
	'SECTION': {
		hasSubFields: true,
		visible: false,
		subFields: {
			3: {
				type: 'dropdown',
				dependent: true,
				label: 'dependent'
			},
			4: {
				type: 'dropdown',
				dependent: true,
				label: 'dependent'
			}
		}
	},
	'DATE': {
		type: 'date',
		selected: false,
		hasSubFields: false,
		field: 'date',
		visible: true
	},
	'DATE_TIME': {
		type: 'date-time',
		selected: false,
		hasSubFields: false,
		field: 'date-time',
		visible: true
	}
};

const URLS = {
	0: "search/autocomplete/assets.json",
	1: "search/autocomplete/requesters.json",
	2: "search/autocomplete/itil_agents.json",
	3: "search/autocomplete/departments.json",
	4: "search/autocomplete/catalog_items.json",
	5: "search/autocomplete/agent_groups.json" ,
	7: "search/autocomplete/cabs.json",
	'-1': "search/autocomplete/custom_objects.json?bo_id="
};

const WS_SPECIFIC_AUTOCOMPLETE_FIELDS = ['asset', 'service_item', 'group', 'custom_object'];

const CATALOG_ITEMS_URL = "search/autocomplete/catalog_items.json";

const FIELD_ID_MAPPING = {
	1: 'lookup',
	2: 'dropdown',
	3: 'dependent',
	4: 'dependent',
	6: 'location',
	'-1': 'custom_object'
};

const PER_PAGE = 30; 

const FIELDS_LIMIT = 30; // supporting 30 custom object fields (25 custom_fields + 5 default_fields(created_at, updated_at, created_by, updated_by, record_id) )

const SECTION_TYPE = 'SECTION';

const AUTO_COMPLETE_TYPE = 'AUTO_COMPLETE';

const DROPDOWN_TYPE = 'DROPDOWN';

const RELATIONSHIP_TYPE = 'RELATIONSHIP';

const NUMBER_TYPE = 'NUMBER';

const DEPENDENT_LABEL = 'dependent';

const RECORDS_PER_PAGE = 50;

const REQUESTER_DETAILS = {
	name: "requester",
	id: 2,
	sId: '2'
}

const DEFAULT_PAGE = 1;

const DEPENDENT_KEY = 3;

const CAT_DEPENDENT_KEY = 4;

const CATALOG_ITEM_ID = 5;

const LOOKUP_ID = 1;

const DROPDOWN_ID = 2;

const LOOKUP_FIELD_TYPE = '1';

const LOCATION = 6;

const RECORD_DISPLAY_ID = 'bo_display_id';

const SHADOW_FIELD_PREFIX = '\uE000';

const SHADOW_FIELDS = Object.freeze([
	'hidden',
	'expanded',
	'selected',
	'content'
]);

const USER_LOOKUPS = {
	'agent': 'details',
	'requester': 'details'
};

const DROPDOWN_SUBFIELDS_NAMES = ['ticket_type', 'priority', 'urgency', 'impact', 'change_type', 'risk', 'release_type', 'language', 'time_zone'];

const NATIVE_OBJECT_IDS = [0, 1, 2, 3, 4, 5, 6, 7] // 0 - assests, 1 - requesters, 2 - agents, 3 - departments, 4 - service items, 5 - groups, 6 - locations, 7 - cabs

const FIELD_LABELS = {
	'ticket': 'fs.modules.Ticket',
	'problem': 'fs.modules.problem',
	'change': 'fs.modules.change',
	'release': 'fs.modules.release',
	'asset': 'fs.common.assets',
	'requester': 'fs.common.all_users',
	'agent': 'fs.common.agents',
	'service_item': 'fs.common.service_item',
	'service_catalog_shared_fields': 'fs.common.service_catalog_shared_fields',
	'group': 'fs.common.groups',
	'location': 'fs.common.locations',
	'department': 'fs.common.departments',
	'cab': 'fs.common.cabs',
	'custom_object': 'fs.business_objects.form.custom_objects'
}

const FIELD_LABELS_MSP = {
	'department': 'fs.common.departments_msp'
}

const VISIBILITY_KEYS = ['field_id', 'source_id', 'field_type', 'catalog_item_id', 'source_name', 'custom_object_id', '_primary', 'lego_related_object_type'];

const FIELD_HEADERS = ['field_name', 'field_type', 'data_source', 'dropdown_field', 'required', 'identity'];

const BO_SOLUTION_ARTICLE_LINK = "https://support.freshservice.com/support/solutions/articles/50000003117-creating-custom-objects";

const GET_ISO_FORMAT_FOR_BO = (value, momentService, dateOnly) => {
	let output;
	let zoneValue;

	if(dateOnly) {
		// LEGO format to UTC (required by date picker)
		// inputFormat => YYYY-MM-DD + time data with zone offset
		zoneValue = momentService.moment(value, 'YYYY-MM-DD').startOf('day').format().split('T');
		// zonevalue will give the start of day '00:00:00-10:00' for given timezone, as date only pickers will always select start of day
		output = momentService.moment(`${value}T${zoneValue[1]}`).locale('en').toISOString();
	} else {
		// LEGO format to UTC (required by date picker)
		// inputFormat => YYYY-MM-DDTHH:mm:ss + zone offset
		zoneValue = momentService.moment(value, 'YYYY-MM-DDTHH:mm:ss').format('Z');
		output = momentService.moment(`${value}${zoneValue}`).locale('en').toISOString();
	}

	return output;
}

const MAP_FIELD_OPTIONS = {
	step_number: "fs.components.import.step-2",
	step_name: "fs.components.import.map-fields",
	mapping_object_name_header: "fs.components.import.object-fields",
	mapping_csv_field_name_header: "fs.components.import.csv-fields"
}

const UPLOAD_FILE_STEP_OPTIONS = {
	step_number: "fs.components.import.step-1",
	step_name: "fs.components.import.upload-select-csv"
}

export {
  FIELD_TYPES,
  VISIBILITY_KEYS,
  FIELD_HEADERS,
  DEPENDENT_KEY,
  URLS,
  DEFAULT_PAGE,
  PER_PAGE,
  CATALOG_ITEM_ID,
  LOOKUP_ID,
  LOOKUP_FIELD_TYPE,
  LOCATION,
  FIELD_ID_MAPPING,
  RECORDS_PER_PAGE,
  SECTION_TYPE,
  AUTO_COMPLETE_TYPE,
  RELATIONSHIP_TYPE,
  DEPENDENT_LABEL,
  FIELDS_LIMIT,
  USER_LOOKUPS,
  RECORD_DISPLAY_ID,
  SHADOW_FIELD_PREFIX,
  SHADOW_FIELDS,
  CAT_DEPENDENT_KEY,
  FIELD_LABELS,
  FIELD_LABELS_MSP,
  CATALOG_ITEMS_URL,
  REQUESTER_DETAILS,
  BO_SOLUTION_ARTICLE_LINK,
  GET_ISO_FORMAT_FOR_BO,
  WS_SPECIFIC_AUTOCOMPLETE_FIELDS,
  DROPDOWN_SUBFIELDS_NAMES,
  NATIVE_OBJECT_IDS,
  DROPDOWN_TYPE,
  DROPDOWN_ID,
  NUMBER_TYPE,
  MAP_FIELD_OPTIONS,
  UPLOAD_FILE_STEP_OPTIONS
};

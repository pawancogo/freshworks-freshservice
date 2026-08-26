import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_COLUMN_WIDTHS = {};

const CELL_COMPONENTS_MAP = {
  id: 'module-clients/list/ember-table-components/id-route-cell',
  name: 'module-clients/list/ember-table-components/name-cell',
  primary_contact: 'module-itil-common/ember-table-components/requester-cell',
  updated_at_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
  state: 'module-clients/list/ember-table-components/status-cell',
  portal_name: 'module-clients/list/ember-table-components/portal-name-cell',
  portal_url: 'module-clients/list/ember-table-components/portal-link-cell',
  email_domains: 'module-clients/list/ember-table-components/email-domains-cell',
  custom_date: 'ui-components/ember-table-wrapper/common-cell-components/date-cell',
  custom_checkbox: 'ui-components/ember-table-wrapper/common-cell-components/checkbox-value-cell',
  custom_dropdown: 'module-clients/list/ember-table-components/dropdown-cell',
};

const IMPORT_PARAMS_OBJECTS = {
	clients: {
		IMPORT_STATUS_URL: 'workspaces-import/import-status',
		FIELD_MAPPING_URL: 'workspaces-import/map-fields',
		IMPORT_URL: 'workspaces-import/import-data',
		SAMPLE_CSV_URL: 'workspaces-import/sample-csv',
		fieldsPath: 'workspace_fields',
	},
	contacts: {
		IMPORT_STATUS_URL: 'contacts-import/import-status',
		FIELD_MAPPING_URL: 'contacts-import/map-fields',
		IMPORT_URL: 'contacts-import/import-data',
		SAMPLE_CSV_URL: 'contacts-import/sample-csv',
		fieldsPath: 'contact_fields',
	},
	locations: {
		IMPORT_STATUS_URL: 'locations-import/import-status',
		FIELD_MAPPING_URL: 'locations-import/map-fields',
		IMPORT_URL: 'locations-import/import-data',
		SAMPLE_CSV_URL: 'locations-import/sample-csv',
		fieldsPath: 'location_fields',
	},
	departments: {
		IMPORT_STATUS_URL: 'departments-import/import-status',
		FIELD_MAPPING_URL: 'departments-import/map-fields',
		IMPORT_URL: 'departments-import/import-data',
		SAMPLE_CSV_URL: 'departments-import/sample-csv',
		fieldsPath: 'department_fields',
	}
};

// In this case add + 1 to account for the header row in the CSV file
const VALIDATION_META_TYPE = {
	clients: { min: 2, max: 1000 + 1, maxFileSize: 10 },
	contacts: { min: 2, max: 3000 + 1, maxFileSize: 10 },
	locations: { min: 2, max: 5000 + 1, maxFileSize: 10 },
	departments: { min: 2, max: 1000 + 1, maxFileSize: 10 }
}

const INFO_TEMPLATE_OPTIONS = {
	clients: {
		title: 'fs.clients.list.import.titles.client_import',
		should_unique_string: "fs.clients.list.import.points.should_unique",
		field_name_point: 'fs.clients.list.import.points.field_names_points.clients',
		unique_field_name: 'fs.clients.list.column_headers.client_name',
		learn_more_link: 'https://msp.support.freshservice.com/en/support/solutions/articles/50000010744-how-to-import-clients',
		learn_more_text: 'fs.clients.list.import.learn.import_clients',
		download_csv_link: IMPORT_PARAMS_OBJECTS.clients.SAMPLE_CSV_URL,
		download_csv_text: 'fs.business_objects.import.info.download-sample-csv',
	},
	contacts: {
		title: 'fs.clients.list.import.titles.contact_import',
		should_unique_string: "fs.clients.list.import.points.should_unique",
		field_name_point: 'fs.clients.list.import.points.field_names_points.contacts',
		unique_field_name: 'fs.common.user_fields.email',
		learn_more_link: 'https://msp.support.freshservice.com/en/support/solutions/articles/50000010749-how-to-import-contacts',
		learn_more_text: 'fs.clients.list.import.learn.import_contacts',
		download_csv_link: IMPORT_PARAMS_OBJECTS.contacts.SAMPLE_CSV_URL,
		download_csv_text: 'fs.business_objects.import.info.download-sample-csv',
	},
	locations: {
		title: 'fs.clients.list.import.titles.location_import',
		should_unique_string: "fs.clients.list.import.points.should_unique_nonclient",
		field_name_point: 'fs.clients.list.import.points.field_names_points.locations',
		unique_field_name: 'fs.clients.list.column_headers.location_name',
		learn_more_link: 'https://msp.support.freshservice.com/en/support/solutions/articles/50000010746-how-to-import-locations',
		learn_more_text: 'fs.clients.list.import.learn.import_locations',
		download_csv_link: IMPORT_PARAMS_OBJECTS.locations.SAMPLE_CSV_URL,
		download_csv_text: 'fs.business_objects.import.info.download-sample-csv',
	},
	departments: {
		title: 'fs.clients.list.import.titles.department_import',
		should_unique_string: "fs.clients.list.import.points.should_unique_nonclient",
		field_name_point: 'fs.clients.list.import.points.field_names_points.departments',
		unique_field_name: 'fs.clients.list.column_headers.department_name',
		learn_more_link: 'https://msp.support.freshservice.com/en/support/solutions/articles/50000010748-how-to-import-departments',
		learn_more_text: 'fs.clients.list.import.learn.import_departments',
		download_csv_link: IMPORT_PARAMS_OBJECTS.departments.SAMPLE_CSV_URL,
		download_csv_text: 'fs.business_objects.import.info.download-sample-csv',
	}
};

const MAP_FIELD_OPTIONS = {
	clients: {
		step_number: "fs.components.import.step-2",
		step_name: "fs.clients.list.import.step2",
		step_name_hasModule: true,
		module: "fs.modules.client",
		modulePlural: "fs.modules.clients",
		mapping_object_name_header: "fs.clients.list.import.map_fields.client-fields",
		mapping_csv_field_name_header: "fs.components.import.csv-fields"
	},
	locations: {
		step_number: "fs.components.import.step-2",
		step_name: "fs.clients.list.import.step2",
		step_name_hasModule: true,
		module: "fs.modules.location",
		modulePlural: "fs.modules.locations",
		mapping_object_name_header: "fs.clients.list.import.map_fields.location-fields",
		mapping_csv_field_name_header: "fs.components.import.csv-fields"
	},
	contacts: {
		step_number: "fs.components.import.step-2",
		step_name: "fs.clients.list.import.step2",
		step_name_hasModule: true,
		module: "fs.modules.contact",
		modulePlural: "fs.modules.contacts",
		mapping_object_name_header: "fs.clients.list.import.map_fields.contact-fields",
		mapping_csv_field_name_header: "fs.components.import.csv-fields"
	},
	departments: {
		step_number: "fs.components.import.step-2",
		step_name: "fs.clients.list.import.step2",
		step_name_hasModule: true,
		module: "fs.modules.department",
		modulePlural: "fs.modules.departments",
		mapping_object_name_header: "fs.clients.list.import.map_fields.department-fields",
		mapping_csv_field_name_header: "fs.components.import.csv-fields"
	}
}

const UPLOAD_FILE_STEP_OPTIONS = {
	step_number: "fs.components.import.step-1",
	step_name: "fs.clients.list.import.step1"
}

const COLUMN_CUSTOMIZER = {
	module: 'workspace',
	columnCustomizer: {
		skipHeaders: { created_at_date: 'created_at_date' }
	},
};

const DEFAULT_QUERY_PARAM_VALUES = {
  page: 1,
  per_page: DEFAULT_TABLE_CONFIG.PER_PAGE,
  order_by: 'updated_at',
  order_type: 'desc',
  es_search: true
};

const TABLE_CONFIG = {
  ...DEFAULT_TABLE_CONFIG,
  FIXED_COLS_DRAG_HANDLE_COLUMN: {
    ...DEFAULT_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
    hidden: false,
  },
  PRESERVE_VALUE_PATH: false,
  TABLE_COLUMN_WIDTHS,
  CELL_COMPONENTS_MAP,
  DEFAULT_QUERY_PARAM_VALUES,
  ...COLUMN_CUSTOMIZER,
  tableHeadersPreferenceSaveURL: 'workspace_views/headers',
  tableViewPreferenceURL: 'workspace_views/set_view_preference'
};

const HEADERS_INCLUDE = [];

export {
	TABLE_CONFIG,
	HEADERS_INCLUDE,
	IMPORT_PARAMS_OBJECTS,
	INFO_TEMPLATE_OPTIONS,
	MAP_FIELD_OPTIONS,
	UPLOAD_FILE_STEP_OPTIONS,
	VALIDATION_META_TYPE
};

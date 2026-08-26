const CLIENT_ERROR_CODES = {
	DUPLICATE_VALUE: 'duplicate_value',
	MAPPED_EMAIL_DOMAIN: 'email_domain_mapped_to_another_client',
};

const DEFAULT_CLIENT_ID = 2;

const MSP_CLIENT_ID = 3;

const DEFAULT_VALUES_TO_SET = {
	state: true,
};

const CLIENT_FORM_FIELD_SECTIONS = {
	CLIENT: 'client_form_fields',
	EMAIL_DOMAINS: 'email_domains',
	PRIMARY_CONTACT: 'primary_contact',
	LOCATION: 'location',
};

const SEARCH_CONSTANTS = {
	SEARCH_DEBOUNCE_MS: 350,
	SEARCH_REQUEST_OPTIONS: { method: 'GET' },
	SEARCH_REQUESTER_URL: `search/autocomplete/requesters?q=%@&qf=name`,
	MIN_SEARCH_LENGTH: 2
};

const FORM_SCHEMA_SECTION_MAPPING = [
    {
        section: CLIENT_FORM_FIELD_SECTIONS.CLIENT,
        schema: 'clientFormSchema',
        componentName: 'module-clients/new/client-fields',
        modelName: 'clientEntryModel'
    },
    {
        section: CLIENT_FORM_FIELD_SECTIONS.EMAIL_DOMAINS,
        schema: 'emailDomainFormSchema',
        componentName: 'module-clients/new/email-fields',
        modelName: 'clientEntryModel'
    },
    {
        section: CLIENT_FORM_FIELD_SECTIONS.PRIMARY_CONTACT,
        schema: 'contactDomainFormSchema',
        componentName: 'module-clients/new/primary-contacts',
        modelName: 'clientEntryModel'
    },
    {
        section: CLIENT_FORM_FIELD_SECTIONS.LOCATION,
        schema: 'locationDomainFormSchema',
        componentName: 'module-clients/new/location',
        modelName: 'locationEntryModel'
    }
]

const FIELD_NAME_MAP = {
	email_domain: 'domain',
	loc_name: 'name',
	loc_state: 'state',
	loc_contact_name: 'contact_name',
	loc_phone: 'phone',
	loc_address: 'address',
	loc_country: 'country',
	loc_city: 'city',
	loc_zipcode: 'zipcode',
};

const IMPORT_BUTTONS_TO_RENDER = [
    {
        label: 'fs.modules.Clients',
        name: 'clients',
        permission: 'canManageClients'
    },
    {
        label: 'fs.modules.Contacts',
        name: 'contacts',
        permission: 'canManageContacts'
    },
    {
        label: 'fs.modules.Departments',
        name: 'departments',
        permission: 'canManageDepartments'
    },
    {
        label: 'fs.common.locations',
        name: 'locations',
        permission: 'canManageLocations'
    },
];

const DATA_TYPES = {
	dropdown_blank: 'string',
	text: 'string',
	paragraph: 'string',
	checkbox: 'boolean',
	date: 'iso-date',
	decimal: 'string',
	url: 'string',
	number: 'number'
}
const VALID_IMAGE_TYPES = ['image/jpeg', 'image/png'];
const CLIENT_IMAGE_MAX_SIZE_IN_MB = 1;
const IMAGE_CROP_OPTIONS = {
	aspectRatio: 1,
	viewMode: 3,
	zoomable: false,
	zoomOnWheel: false,
	zoomOnTouch: false
}

const CLIENT_STATES = {
    active: 'active',
    archived: 'archived',
    inactive: 'inactive'
};

// for backward compatibility with workspace filter API
const CLIENT_STATES_OLD = {
    1: 'active',
    2: 'archived',
    3: 'inactive'
};

export {
    CLIENT_ERROR_CODES,
    DEFAULT_VALUES_TO_SET,
    CLIENT_FORM_FIELD_SECTIONS,
    FORM_SCHEMA_SECTION_MAPPING,
    FIELD_NAME_MAP,
    IMPORT_BUTTONS_TO_RENDER,
    DATA_TYPES,
    VALID_IMAGE_TYPES,
    IMAGE_CROP_OPTIONS,
    CLIENT_IMAGE_MAX_SIZE_IN_MB,
    DEFAULT_CLIENT_ID,
    CLIENT_STATES,
    CLIENT_STATES_OLD,
    SEARCH_CONSTANTS,
    MSP_CLIENT_ID
}

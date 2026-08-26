import { validator } from 'ember-cp-validations';
import { URL_REGEX } from 'freshservice/constants/app-constants';

const DOMAIN_API_PAGE_LIMIT = 100;

const FIELD_TYPES_TO_VALIDATE = ["number-field"];

const AUTOCOMPLETE_FIELDS = ['department_id', 'user_id', 'group_id', 'agent_id', 'location_id'];

const APPLICATION_FIELD_VALIDATORS = {
	'number-field': (allowBlank = false) => validator('number', {
		allowBlank: allowBlank,
		allowNone: allowBlank,
		allowString: true,
		gte: -999999999,
		lte: 999999999
	}),
	'decimal-field': (allowBlank = false) => validator('decimal', {
		allowBlank: allowBlank,
	}),
	'checkbox-field': () => validator('inclusion', {
		messageKey: 'fs.validation.required',
		allowBlank: false,
		in: [true]
	}),
	'url-field': (allowBlank) => validator('format', {
		regex: URL_REGEX,
		messageKey: 'fs.validation.invalid_url_format',
		allowBlank: allowBlank
	}),
	'default-length': () => validator('length', {
		max: 255
	}),
	'default': () => validator('presence', {
		messageKey: 'fs.validation.required',
		presence: true,
		ignoreBlank: true
	})
};

const FIELD_TYPE = {
	text: 'text-field',
	date: 'date-field',
	date_only: 'date-field',
	bigint: 'number-field',
	integer: 'number-field',
	number: 'number-field',
	checkbox: 'checkbox-field',
	paragraph: 'textarea-field',
	dropdown: 'power-select-field',
	nested_field: 'power-select-dependent-field'
};

const DATA_TYPE = {
	dateonly: 'date',
	datetime: 'date',
	decimal: 'number',
	integer: 'number',
	string: 'string',
	text: 'string',
	boolean: 'boolean'
};

const AUTOCOMPLETE_LINK = {
	department_id: 'search/autocomplete/departments',
	user_id: 'search/autocomplete/requesters',
	group_id: 'groups/autocomplete',
	agent_id: 'search/autocomplete/agents',
	location_id: 'locations/search',
}

const DATE_FIELD_OPTIONS = {
	dateFormat: '',
	allowClear: true
}

export {
	DATA_TYPE,
	FIELD_TYPE,
	AUTOCOMPLETE_LINK,
	DATE_FIELD_OPTIONS,
	AUTOCOMPLETE_FIELDS,
	DOMAIN_API_PAGE_LIMIT,
	FIELD_TYPES_TO_VALIDATE,
	APPLICATION_FIELD_VALIDATORS
}

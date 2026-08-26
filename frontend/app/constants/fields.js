const REQUESTER_FIELD_TRANSFORM_CONFIG = { 
	optionValuePath: 'details', 
	valueFormat: 'string', 
	alternatePath: 'id', 
	alternateFormat: 'number' 
};

const SR_FIELD_TRANSFORM_CONFIG = { 
	optionValuePath: 'email',
	valueFormat: 'string',
	alternatePath: 'details',
	skipId: true
};

export { 
	REQUESTER_FIELD_TRANSFORM_CONFIG,
	SR_FIELD_TRANSFORM_CONFIG
};
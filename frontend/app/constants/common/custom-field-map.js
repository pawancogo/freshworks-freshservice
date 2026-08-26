/* 
	NOTE: Decimal and Number fields are marked as text field to support proper validations
*/
const FIELD_TYPE_MAP = {
	1001: 'text',
	1003: 'dropdown',
	1006: 'checkbox',
	1008: 'paragraph',
	1007: 'date',
	1009: 'url',
	1010: 'text',    // Decimal
	1004: 'text',    // Number
	1021: 'text',    // Number
	501: 'lookup_bigint',
	502: 'multi_lookup',
	1019: 'multi_select_dropdown',
	1024: 'static_rich_text',
	1015: 'section',
	1011: 'radio',
	1012: 'email',
	1014: 'file',
	1028: 'rich_text'
}

const INPUT_TYPE_MAP = (function() {
	let reverseMap = {}, fieldKey;
	for(fieldKey in FIELD_TYPE_MAP) {
		reverseMap[FIELD_TYPE_MAP[fieldKey]] = parseInt(fieldKey);
	}

	return reverseMap;
})();


const DROPDOWN_INPUTS = ['power-select-field', 'auto-complete', 'multi-select-dropdown-field', 'power-select-dependent-field']
const RTE_FIELD_TYPE = 1028;

const LOOKUP_MAP = {
	501: 'auto_complete',
	502: 'auto_complete'
}

const ATTR_MAP = {
	1006: {
		name: 'boolean',
		options: {}
	},
	1007: {
		name: 'iso-date',
		options: {
			nullOnEmpty: true
		}
	},
	1019: {
		name: 'raw',
		options: {}
	},
	1028: {
		name: 'rich-text',
		options: {}
	},
	501: {
		name: 'auto-complete',
		options: {
			optionValuePath: 'id',
			optionLabelPath: 'value',
			valueFormat: 'string',
			skipId: true,
			normalizeLabelPath: 'name'
		}
	},
	502: {
		name: 'auto-complete',
		options: {
			optionValuePath: 'id',
			multiple: true,
			optionLabelPath: 'value',
			valueFormat: 'string',
			skipId: true,
			normalizeLabelPath: 'name'
		}
	}
}

/* 
	Formula field evalservType mapping for expression evaluation API
	
	Maps field type codes to eval-serv API return types.
	This is DIFFERENT from FIELD_TYPE_MAP because:
	- FIELD_TYPE_MAP: Used for rendering (what UI component to use)
	- FORMULA_EVALSERV_TYPE_MAP: Used for eval-serv API (what data type eval-serv returns)
	
	Example differences:
	- Number fields (1004, 1021) render as 'text' input, but eval-serv returns 'number' type
	- Decimal fields (1010) render as 'text' input, but eval-serv returns 'decimal' type
	- Checkbox (1006) renders as 'checkbox', but eval-serv returns 'boolean' type
	
	Note: Type 1007 represents both date and date-time fields.
	The actual evalservType ('date' or 'date_time') is determined at runtime
	based on field_options.date_only flag in sr-form.js
*/
const FORMULA_EVALSERV_TYPE_MAP = {
	1001: 'text',      // text
	1004: 'number',    // number (FIELD_TYPE_MAP has 'text' for rendering)
	1006: 'boolean',   // checkbox (FIELD_TYPE_MAP has 'checkbox' for rendering)
	1007: 'date_time', // date/datetime - runtime override based on date_only flag
	1010: 'decimal',   // decimal (FIELD_TYPE_MAP has 'text' for rendering)
	1021: 'number'     // bigint (FIELD_TYPE_MAP has 'text' for rendering)
}

export {
	FIELD_TYPE_MAP,
	INPUT_TYPE_MAP,
	LOOKUP_MAP,
	DROPDOWN_INPUTS,
	ATTR_MAP,
	RTE_FIELD_TYPE,
	FORMULA_EVALSERV_TYPE_MAP
}

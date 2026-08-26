import { Factory, trait } from 'ember-cli-mirage';

/**
 * Factory for generating service item custom field schemas
 * Used for testing formula fields and other custom field behaviors
 * 
 * Usage:
 *   server.build('service-item-field', { name: 'my_field', label: 'My Field' })
 *   server.build('service-item-field', 'number', { name: 'price', label: 'Price' })
 *   server.build('service-item-field', 'decimal', { name: 'amount', label: 'Amount' })
 *   server.build('service-item-field', 'section', { name: 'my_section', label: 'Section' })
 * 
 * For formula fields, use the buildFormulaField helper in tests instead
 */

// Custom field type constants
const FIELD_TYPE = {
	TEXT: 1001,
	NUMBER: 1004,
	CHECKBOX: 1006,
	DATE: 1007,
	PARAGRAPH: 1008,
	DECIMAL: 1010,
	SECTION: 1015,
	URL: 1009
};

export default Factory.extend({
	id(i) {
		return `field-${i + 1}`;
	},

	name(i) {
		return `field_${i + 1}`;
	},

	label(i) {
		return `Field ${i + 1}`;
	},

	position(i) {
		return i + 1;
	},

	type() {
		return FIELD_TYPE.TEXT;
	},

	parent_id: null,
	custom: true,
	editable: true,
	deleted: false,
	required: false,
	visible: true,
	validatable: true,
	builder: true,
	internal: true,

	column_name() {
		return `string_ri_${String(this.position).padStart(2, '0')}`;
	},

	account_id: 1,
	form_id: 999,
	field_class: null,
	link: null,
	placeholder: '',

	// API format (snake_case) - Ember serializer transforms to fieldOptions (camelCase)
	field_options() {
		return {
			visible_in_agent_portal: 'true',
			visible_in_portal: 'true'
		};
	},

	derived: false,
	encrypted: false,

	reference() {
		return { form_id: null, field_id: null, field_options: {}, validations: {} };
	},

	choices() {
		return [];
	},
	fields() {
		return [];
	},
	regex() {
		return {};
	},

	formserv_field_name() {
		return `cf_${this.name}_999`;
	},

	// Trait for number fields
	number: trait({
		type: FIELD_TYPE.NUMBER,
		column_name() {
			return `number_ri_${String(this.position).padStart(2, '0')}`;
		}
	}),

	// Trait for decimal fields
	decimal: trait({
		type: FIELD_TYPE.DECIMAL,
		column_name() {
			return `decimal_ri_${String(this.position).padStart(2, '0')}`;
		}
	}),

	// Trait for checkbox/boolean fields
	checkbox: trait({
		type: FIELD_TYPE.CHECKBOX,
		column_name() {
			return `checkbox_ri_${String(this.position).padStart(2, '0')}`;
		}
	}),

	// Trait for date fields (date-time)
	date: trait({
		type: FIELD_TYPE.DATE,
		column_name() {
			return `date_ri_${String(this.position).padStart(2, '0')}`;
		}
	}),

	// Trait for date-only fields
	dateOnly: trait({
		type: FIELD_TYPE.DATE_ONLY,
		column_name() {
			return `date_ri_${String(this.position).padStart(2, '0')}`;
		}
	}),

	// Trait for paragraph fields
	paragraph: trait({
		type: FIELD_TYPE.PARAGRAPH,
		column_name() {
			return `paragraph_ri_${String(this.position).padStart(2, '0')}`;
		}
	}),

	// Trait for section fields
	section: trait({
		type: FIELD_TYPE.SECTION
	})
});

/**
 * Helper function to build a formula field
 * Use this instead of the factory directly for formula fields
 * 
 * @param {Object} server - Mirage server instance
 * @param {string} expression - Formula expression (e.g., 'concat({{field1}})')
 * @param {string[]} dependentFields - Array of field names the formula depends on
 * @param {Object} overrides - Additional field properties
 * @returns {Object} - Complete formula field schema (API format)
 */
function buildFormulaField(server, expression, dependentFields = [], overrides = {}) {
	const field = server.build('service-item-field', {
		editable: false,
		...overrides
	});
	
	// Preserve any existing field_options (like date_only) from overrides
	const existingFieldOptions = field.field_options || {};
	
	field.field_options = {
		...existingFieldOptions,
		formula: 'true',
		expr: expression,
		expression_details: {
			ui_expr: expression,
			other_entity_fields: { item: [] },
			form_fields: dependentFields
		}
	};
	
	return field;
}

/**
 * Helper function to build a formula field with hint/help text
 * 
 * @param {Object} server - Mirage server instance
 * @param {string} expression - Formula expression
 * @param {string[]} dependentFields - Array of field names the formula depends on
 * @param {string} helpText - Help text for the formula field
 * @param {Object} overrides - Additional field properties
 * @returns {Object} - Complete formula field schema with hint (API format)
 */
function buildFormulaFieldWithHint(server, expression, dependentFields = [], helpText = '', overrides = {}) {
	const field = buildFormulaField(server, expression, dependentFields, overrides);
	field.field_options.help_text = helpText;
	return field;
}

/**
 * Helper function to build a section field
 * 
 * @param {Object} server - Mirage server instance
 * @param {Object[]} childFields - Array of child field objects inside the section
 * @param {Object} overrides - Additional field properties
 * @returns {Object} - Complete section field schema (API format)
 */
function buildSectionField(server, childFields = [], overrides = {}) {
	const field = server.build('service-item-field', 'section', overrides);
	
	field.field_options = {
		...field.field_options,
		isSection: 'true'
	};
	field.fields = childFields;
	
	return field;
}

// Export field types and helpers for use in tests
export { FIELD_TYPE, buildFormulaField, buildFormulaFieldWithHint, buildSectionField };

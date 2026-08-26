import { get, set } from '@ember/object';

/**
 * Usage:
 * this.formHelper = new FormSchemaHelper(this.formSchema);
 * const field = this.formHelper.getField('<field_name>');
 * this.formHelper.updateField('<field_name>', { hidden: true });
 * const isHidden = this.formHelper.getFieldProperty('<field_name>', 'hidden');
 */
export default class FormSchemaHelper {
	constructor(formSchema) {
		this.formSchema = formSchema;
	}

	findFieldRecursive(fields, fieldName) {
		const stack = [...fields];

		while (stack.length) {
			const field = stack.pop();
			if (field.name === fieldName) {
				return field;
			}
			if (field.fields && field.fields.length) {
				stack.push(...field.fields);
			}
		}

		return null;
	}

	getField(fieldName) {
		return this.findFieldRecursive(this.formSchema.fields, fieldName);
	}

	getFieldProperty(fieldName, property) {
		const field = this.getField(fieldName);
		return field && get(field, property);
	}

	updateField(fieldName, updates) {
		const field = this.findFieldRecursive(this.formSchema.fields, fieldName);
		if (!field) return;

		for (let key in updates) {
			Object.prototype.hasOwnProperty.call(updates, key) && set(field, key, updates[key]);
		}
	}
}

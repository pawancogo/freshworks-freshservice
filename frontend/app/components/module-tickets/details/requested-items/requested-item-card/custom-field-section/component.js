import Component from '@glimmer/component';

export default class CustomFieldSectionComponent extends Component {
	/**
	 * Returns true if the value should be displayed for this field.
	 * @param {*} value - The field value
	 * @param {Object} [field] - Optional field descriptor (e.g. cf/nf) with field_type
	 */
	hasDisplayableValue(value, field) {
		if (value == null || value === '') return false;

		const fieldType = field?.field_type;
		switch (fieldType) {
			case 'custom_checkbox':
				return value === true;
			default:
				if (Array.isArray(value)) return value.length > 0;
				return true;
		}
	}
}

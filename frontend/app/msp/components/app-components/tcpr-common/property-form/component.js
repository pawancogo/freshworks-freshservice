import PropertyFormComponent from 'freshservice/components/app-components/tcpr-common/property-form/component';

export default class MSPPropertyFormComponent extends PropertyFormComponent {
	updateLocationLookupFields(schema) {
		if (schema && schema.fields) {
			schema.fields.forEach((field) => {
				const isLocationField =
					field.customLookup &&
					field.link.includes('search/autocomplete/locations');
				if (isLocationField) field.optionLabelPath = 'name';
			});
		}
	}
}

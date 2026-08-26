// AssetTypeFields will be used modified with required data from existing asset type fields for services
function getModifiedAssetTypeFields(schema, additionalFields = false) {
	const assetTypeFields = schema.assetTypeFields.all();
	const assetTypeFieldsSerialised = this.serialize(assetTypeFields);

	assetTypeFieldsSerialised.asset_type_fields = assetTypeFieldsSerialised.asset_type_fields.map((assetTypeField) => {
		if (assetTypeField.field_header === 'Services') {
			return ({
				...assetTypeField,
				fields: assetTypeField.fields.map((field) => {
						if (field.name === 'health_11') {
							return { ...field, choices: [['Needs Attention', 'Needs Attention'], ['Operational', 'Operational']] };
						} else if (additionalFields && field.name === 'level1_11') {
							return { ...field, required: true };
						}
						return field;
					}
				)
			});
		} else if (assetTypeField.field_header === 'Assignment') {
			return additionalFields ? ({
				...assetTypeField,
				fields: assetTypeField.fields.map((field) => ['location_id', 'department_id', 'user_id', 'assigned_on'].includes(field.name) ? ({
					...field,
					required: true
				}) : field)
			}) : assetTypeField;
		} else {
			return assetTypeField;
		}
	});

	return {
		asset_type_fields: assetTypeFieldsSerialised.asset_type_fields
	}
}

export {
	getModifiedAssetTypeFields
}

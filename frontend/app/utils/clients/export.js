export const generateExportFormFields = (exportFields) => {
	const transformField = (fieldName, fieldLabel, isDefaultField) => {
		return {
			name: fieldName,
			label: fieldLabel,
			value: fieldLabel,
			isDefaultField,
			isNestedField: false,
			inputType: 'checkbox-field',
			editable: true,
			id: fieldName,
			optionValuePath: 'id',
			optionLabelPath: 'value',
			disableCamelize: true,
			fieldClasses: 'export-fields',
			getChoices: [
				{
					id: fieldName,
					value: 'true',
					dependentIds: {
						field: [],
					},
				},
			],
			fieldOptions: {
				showDependentField: false,
			},
			fields: [],
		};
	};

	const exportFormFields = exportFields.map(({ value, label, default_field }) =>
		transformField(value, label, default_field)
	);

	return {
		fields: exportFormFields,
	};
};

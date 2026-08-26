import { EXPORT_CONSTANT_FIELDS, EXPORT_FIELDS_NAME_ALIAS, EXPORT_FIELDS_LABEL_ALIAS } from "freshservice/constants/common/export_module_fields";

const generateDefaultFields = (field, intl, module) => {
	const FIELDS_NAME_ALIAS	= EXPORT_FIELDS_NAME_ALIAS[module];
	let fieldName	= FIELDS_NAME_ALIAS && FIELDS_NAME_ALIAS[field.name] || field.name;
	const FIELDS_LABEL_ALIAS	= EXPORT_FIELDS_LABEL_ALIAS[module];
	let fieldLabel	= FIELDS_LABEL_ALIAS && FIELDS_LABEL_ALIAS[field.name] ? intl.t(FIELDS_LABEL_ALIAS[field.name]) : intl.t(field.label);
	return {
		name: fieldName,
		label: fieldLabel,
		isDefaultField: true,
		inputType: "checkbox-field",
		editable: true,
		optionValuePath: 'id',
		disableCamelize: true,
		fieldClasses: 'export-fields'
	}
}

const fieldMap = {
    'checkbox-field': (field, intl, module, exportFieldNameAlias, extras) => {

        const isPcrModule               = extras?.isTcprModule && !extras?.isTicketModule;
        const hasNestedFields           = field.nestedFields?.length > 0;
        let nestedFields                = [];
        let fieldIds                    = [];
        let inputFieldType              = hasNestedFields? 'checkbox-dependent-field':'checkbox-field';
        const FIELDS_NAME_ALIAS         = EXPORT_FIELDS_NAME_ALIAS[module];
        let fieldName                   = FIELDS_NAME_ALIAS && FIELDS_NAME_ALIAS[field.name] || field.name;
        const FIELDS_LABEL_ALIAS        = EXPORT_FIELDS_LABEL_ALIAS[module];
        let fieldLabel                  = FIELDS_LABEL_ALIAS && FIELDS_LABEL_ALIAS[field.name] ? intl.t(FIELDS_LABEL_ALIAS[field.name]) : field.label;
        const CHANGE_DEFAULT_ALIASED_PLANNING_FIELDS    = ['plan__change_reason', 'plan__change_impact', 'plan__change_plan', 'plan__backout_plan'];

        // For change module planning field labels should be prepended with `Planning - `
        if (module === 'change' && (fieldName.startsWith('cf_cfp_') || CHANGE_DEFAULT_ALIASED_PLANNING_FIELDS.includes(fieldName))) {
            fieldLabel = `${intl.t('fs.changes.planning')} - ${fieldLabel}`;
        }

        if(hasNestedFields) {
            field.nestedFields.forEach(nestedField => {
                nestedFields.push({
                    id: nestedField.name,
                    value: isPcrModule ? nestedField.label : nestedField.export_label, // For PCR modules `label` will be used as value to get the field translation (in parity with legacy)
                    name: nestedField.name,
                    label: nestedField.label,
                    isDefaultField: field.defaultField,
                    inputType: inputFieldType,
                    editable: true,
                    optionValuePath: 'id',
                    optionLabelPath: 'value',
                    disableCamelize: true,
                    fieldClasses: 'nested-checkbox-field',
                    fieldOptions: {
                        showDependentField: hasNestedFields
                    }
                });
                fieldIds.push(nestedField.name)
            });
        }

        return {
            name: exportFieldNameAlias[field.name] || fieldName,
            label: fieldLabel,
            value: isPcrModule ? fieldLabel : field.exportLabel, // For PCR modules `label` will be used as value to get the field translation (in parity with legacy)
            isDefaultField: field.defaultField,
            isNestedField: hasNestedFields,
            inputType: inputFieldType,
            editable: true,
            id: field.name,
            optionValuePath: 'id',
            optionLabelPath: 'value',
            disableCamelize: true,
            fieldClasses: 'export-fields',
            getChoices: [{ id: field.name, value: 'true', dependentIds: { field: fieldIds }}],
            fieldOptions: {
                showDependentField: hasNestedFields
            },
            fields: hasNestedFields ? nestedFields : []
        }
    }
}



export default function exportFieldsBuilder(defaultFields, customFields , intl, module, exportFieldNameAlias, extras) {
    let formSchema = [];

    defaultFields.forEach((field) => {
        formSchema.push(fieldMap['checkbox-field'](field, intl, module, exportFieldNameAlias, extras));
    });

    // Adding constant fields
    if(EXPORT_CONSTANT_FIELDS[module]?.length){
        EXPORT_CONSTANT_FIELDS[module].map(field => {
            formSchema.push(generateDefaultFields(field, intl, module));
        });
    }

    // Adding Custom fields
    if(customFields.length){
        customFields.forEach(field => {
            formSchema.push(fieldMap['checkbox-field'](field, intl, module, exportFieldNameAlias, extras));
        });
    }

    return { fields: formSchema };
}

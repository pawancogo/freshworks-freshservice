    import { set } from '@ember/object';
    /**
	 * find nested field 
	 */
	const findNestedField = (parentField, name) => {
        if(!parentField) {
			return undefined;
		} else if(parentField.name === name) {
			return parentField;
		} else {
			return findNestedField(parentField.fields[0], name);
		}
	}

	/**
	 * Reset validation flag in modelSchema for the nested field and all the child of that field
	 */
	const disableNestedFieldValidation = (model, formField) => {
        if(!formField || !formField.fields.length) {
            return null;
		}
		set(model, `${formField.fields[0].name}_validate`, false);
		return disableNestedFieldValidation(model,formField.fields[0]);
	}

	/**
	 * Sets flag in model based on form fields choices
	 * these flag will toggle validations in the nested fields drop
     * 
     * formfield must have isNestedField - flag and levels - array
     * levels array holds the names of all the levels in nested field
     * 
     * ref: po-add-to-inventory/form/component.js file
     * 
	 * @param {Object} model
	 * @param {String} property
	 * @param {String} value
     *  @param {String} formSchema
	 */
	const modifyNestedFieldValidation = (model, property, value, formSchema) => {
		const fieldName = property.split(".")[1];
		const primaryField = formSchema.fields.find((field) => {
			return field.isNestedField && field.levels.indexOf(fieldName) > -1;
		});
		
		if(primaryField) {
			const formField = findNestedField(primaryField, fieldName);
			if (formField) {
				const choice = formField.getChoices.find((f) => f.id === value);
				if (
					choice &&
					choice.dependentIds &&
					choice.dependentIds.choice &&
					choice.dependentIds.choice.length
				) {
					set(model, `${formField.fields[0].name}_validate`, true);
				} else if (formField.fields.length) {
					disableNestedFieldValidation(model, formField);
				}
			}
		}
    }
    


export default modifyNestedFieldValidation;
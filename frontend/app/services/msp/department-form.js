import Service, { inject as service } from '@ember/service';
import { DATA_TYPES } from 'freshservice/constants/clients/common';
import DepartmentCustomField from 'freshservice/msp/models/fragments/department/custom-field';
import fetchFieldsAndDefineCustomFragByType from 'freshservice/utils/define-custom-frag-by-type';
import populateValidations from 'freshservice/utils/populate-validations';
import { COMMON_FIELDS_VALIDATORS } from 'freshservice/constants/common/validator';
import { validator, buildValidations } from 'ember-cp-validations';

export default class MSPDepartmentFormService extends Service {
	@service store;
	@service formservFormSchema;

	MODULE_NAME = 'department';
	MODULE_FORM_FIELD = 'departmentFormField';
	CUSTOM_FIELDS_FRAGMENT = DepartmentCustomField;

	async fetchFormFields(callbacks) {
		return await this.formservFormSchema.generateFormSchema(
			this.MODULE_FORM_FIELD,
			callbacks,
			null,
			this.store.peekAll(this.MODULE_FORM_FIELD)
		);
	}

	async reopenCustomFieldsInDepartment() {
		await fetchFieldsAndDefineCustomFragByType({
			module: 'department',
			customFieldFragment: DepartmentCustomField,
			store: this.store,
			dataTypes: DATA_TYPES,
		});
	}

	buildValidationSchema(model, fields) {
		let validationsJSON = populateValidations(fields, {
			camelize: true,
			disableCamelizeForCustomFields: true,
			customValidator: COMMON_FIELDS_VALIDATORS,
		});
		validationsJSON?.name.push(
			validator('presence', {
				presence: true,
				allowBlank: false,
			}),
			validator('length', {
				min: 1,
				max: 255,
			})
		);
		model.reopen(buildValidations(validationsJSON));
	}


}

import TCPREditFormComponent from 'freshservice/Class/components/tcpr/edit-form';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';
import { EDIT_PROBLEM_FORM_FIELDS as EDIT_CHANGE_FORM_FIELDS } from 'freshservice/constants/problems/details/edit-form';
import { A } from '@ember/array';
import { set } from '@ember/object';

import { EDIT_FIELD_ALIAS } from 'freshservice/constants/changes/details/edit-form';
import { requesterFieldSearchUrl } from 'freshservice/constants/common/form-callbacks/common';
import FieldUtils from 'freshservice/utils/field-utils';

export default class ModuleChangesDetailsEditFormComponent extends TCPREditFormComponent {
	moduleConfig     = MODULE_CONFIG;
	formFieldsSchema = [...EDIT_CHANGE_FORM_FIELDS];

	moduleBased = {
		addCommonFieldOpts: true,
		validationFields : [],
		schemaFields     : []
	};

	populateCommonFieldOptsForFields(fieldSchema, formFields) {
		const name = EDIT_FIELD_ALIAS[fieldSchema.name] || fieldSchema.name;

		const formField = A(formFields).findBy('name', name);

		if (formField) {
			if(formField.hint) {
				this.hintConfig[fieldSchema.name] = 'ui-components/form-fields/form-hint';
				set(fieldSchema, 'hint', { helpText: formField.helptext, renderAsPlainText: true });

				let placeholder = formField.placeholder;
				set(fieldSchema, 'placeholder', placeholder);

				FieldUtils.addPlaceholderOptionForDropdownField(fieldSchema, formField);

				fieldSchema.fieldOptions
					? set(fieldSchema.fieldOptions, 'hintPosition', 'bottom')
					: set(fieldSchema, 'fieldOptions', { hintPosition: 'bottom' })
			}

			if((name === EDIT_FIELD_ALIAS.requesterId)) {
				const searchUrl = requesterFieldSearchUrl(formField);
				set(fieldSchema, 'link', searchUrl);
			}
		}

		return fieldSchema;
	}
}

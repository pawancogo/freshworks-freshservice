import { A } from '@ember/array';
import TIME_ENTRY_FIELD_CONFIG_BY_NAME from 'freshservice/constants/time-entries/time-entry-field-config';
import { DEFAULT_FIELD_CONFIG_FOR_ANY_TYPE } from '../form-field-configs/default';
import { fetchAgents } from './common';

const TIME_ENTRY_CALLBACK = (options, fields, intl, fieldMap, currentAccount, currentUser, agentsGroups) => {
    let formSchema = A([]);

	fields.map(field => {
		const ignoreIfTaskField = (options.ignoreTaskField && field.name == 'task_id')

		if(field.domType in options.defaultFieldMap && !ignoreIfTaskField) {
			let fieldConfig;
			let fieldType = options.defaultFieldMap[field.domType];

			if(fieldType === 'date-time-field' && field.fieldOptions.date_only) {
					fieldType = 'date-field';
			}

			let _options = {
				...DEFAULT_FIELD_CONFIG_FOR_ANY_TYPE,
				...TIME_ENTRY_FIELD_CONFIG_BY_NAME[field.name],
				removeDefaultPrefixForCustomFields: true,
				appendPrefixForCustomFields: 'customFields.',
				...options,
				disableCamelize: !field.default
			}

			if(field.domType === 'dropdown_blank' && field.choices.length) {
				_options.getChoices = field.choices.toArray();
				_options.optionValuePath = '_id';
			}

			if(field.name === 'task_id') {
				fieldType = 'auto-complete';
				_options.link = options.taskSearchApi;
			}

			if(field.placeholder) {
				_options.placeholder = field.placeholder;
			}
			
			fieldConfig = fieldMap[fieldType](field, intl, _options, currentAccount, field.fields);

			if(field.name === 'task_id') {
				fieldConfig.optionValuePath = _options.optionValuePath;
			}

			if(fieldConfig.name === 'agent_id') {
				if(agentsGroups) {
					fieldConfig.getChoices = fetchAgents({agentsGroups});
				}
				if(options.isEdit) {
					fieldConfig.editable = false;
				}
			}

			if(field.name === 'time_spent') {
				fieldConfig.fieldOptions = {hintPosition: 'bottom'}
			}

			if(fieldConfig.inputType === 'date-time-split-field') {
				fieldConfig.fieldOptions = fieldConfig.fieldOptions || {};
				fieldConfig.fieldOptions.twentyFourHrFormat = currentUser.istwentyFourHrFormat;
			}

			if(fieldConfig.name == 'task') {
				if(options.isEdit) {
					fieldConfig.editable = false;
				}
			}

			if(options.disableActions) {
				fieldConfig.editable = false;
			}

			formSchema.pushObject(fieldConfig);
		}
	});

	return formSchema;
}

export default TIME_ENTRY_CALLBACK;

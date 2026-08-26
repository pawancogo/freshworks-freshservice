import nestedBuilder from 'freshservice/utils/construct-nested-field-choices';

import { A } from '@ember/array';
import { assert } from '@ember/debug';
import { set } from '@ember/object';
import { convertChoiceIdToString } from 'freshservice/utils/common';
import { buildSectionFieldChoices } from 'freshservice/utils/form-field-utils/section-fields';
import { getFieldNameAlias } from 'freshservice/constants/module-view';
import { htmlSafe } from '@ember/template';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { LOOKUP_DATA_SOURCE_MAP, setLocationConfigForAutoComplete } from 'freshservice/constants/common/form-field-configs/default';
import { CUSTOM_DATE_ONLY_TIME_FIELDS, CUSTOM_DATE_TIME_FIELDS, CUSTOM_DATE_OPERATORS } from 'freshservice/constants/filter-fields-options';
import { getAutocompleteSearchUrl } from 'freshservice/utils/workspace';
import translatePaths from 'freshservice/utils/translate-path-value';
import { unescapeAndSanitize } from 'freshservice/helpers/unescape-and-sanitize';
import { SANITIZE_OPTIONS } from 'freshservice/constants/portal-designer';
import { buildFBAutocompleteSchema } from 'freshservice/utils/form-field-utils/autocomplete-field-config';
import { AUTOCOMPLETE_LOOKUP_URLS } from 'freshservice/constants/common/autocomplete-field-constants';

const DEFAULT_FIELD_CONFIG = {
	default_requester: {
		link: '/search/autocomplete/requesters'
	},
	default_tags: ({workspaceId, module, currentAccount}) => ({
		link: getAutocompleteSearchUrl({ workspaceId, module, path: 'tags', setHost: true, currentAccount })
	}),
	default_department: ({workspaceId, module, currentAccount}) => ({
		link: getAutocompleteSearchUrl({ workspaceId, module, path: 'search/autocomplete/departments', setHost: true, currentAccount })
	}),
	...AUTOCOMPLETE_LOOKUP_URLS
};

const isCustomField = (field, parentField) => {
	// If parent is custom field then child will also custom field
	return parentField ? isCustomField(parentField) : !(field.defaultField || field.default);
}

const getName = (field, { removeDefaultPrefixForCustomFields, appendPrefixForCustomFields, name, overrideFieldNameAlias }, parentField) => {
	if (field) {
		const aliasFromConfig = name;
		const _isCustomField = isCustomField(field, parentField);
		if (_isCustomField) {

			// TODO: once adding 'cf_' is removed from ticket-form-fields serilizer we can remove the code for removing 'cf_'
			const name = removeDefaultPrefixForCustomFields ? field.name.replace('cf_', '') : field.name;
			return appendPrefixForCustomFields ? appendPrefixForCustomFields + name : name;
		}

		return aliasFromConfig || getFieldNameAlias(overrideFieldNameAlias)?.[field.name] || field.name;
	}
}

const getEditable = (field, config) => {
	if(field) {
		if('hasEditPermission' in config) {
			return config.hasEditPermission;
		}
		return true;
	}
}

const getSearchEnabled = (field, config) => {
	if(field) {
		if('searchEnabled' in config) {
			return config.searchEnabled
		}
		return false
	}
}

const getPosition = (field, config) => {
	if(field) {
		if('shouldUsePosition' in config) {
			return config?.position || field.position;
		}
		return null;
	}
}

// custom lookup 'location' field config
const setLocationConfig = (field, config, locationsService) => {
	if (field.lookupConfig?.data_source &&
		LOOKUP_DATA_SOURCE_MAP[field.lookupConfig.data_source] === 'locations') {
		config.optionLabelPath = 'name';
		config.optionValuePath = 'id';
		if (!config.fieldOptions) config['fieldOptions'] = { allowClear: true };
		set(config.fieldOptions, 'optionsComponent', 'ui-components/dropdown/location');
		config.getChoices = locationsService.choices;
	}
}

const fieldMap = {
	'dependent-date-range-field': (field, intl, config = {}, currentAccount) => {
		const dateFormat = helpdeskDateFormats[currentAccount.dateFormat];
		const timePeriodName = getName(field, config) ? getName(field, config) + '_time_period' : 'time_period';
		const depedantFieldId = getName(field, config) ? getName(field, config) + '_date_range' : 'date_range'

		return {
			name: getName(field, config),
			label: field.label,
			optionValuePath: config?.optionValuePath || 'id',
			optionLabelPath: config?.optionLabelPath || 'label',
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			placeholder: dateFormat,
			inputType: 'power-select-dependent-field',
			renderInPlace: true,
			disableCamelize: config.disableCamelize || false,
			editable: getEditable(field, config),
			required: field.required || field.requiredForAgents,
			fieldOptions: config?.fieldOptions || { allowClear: getEditable(field, config) },
			fieldClasses: 'created-at-field',
			getChoices: convertChoiceIdToString(field),
			fields: [{
				id: depedantFieldId,
				label: intl.t('fs.common.choose_range'),
				placeholder: `${dateFormat} - ${dateFormat}`,
				name: timePeriodName,
				editable: true,
				disableCamelize: config.disableCamelize || false,
				inputType: 'date-range-field',
				fieldOptions: {
					allowClear: false,
					// can be removed once intl addon is added in formserv addon
					translations: {
						cancel: intl.t('fs.common.cancel'),
						update: intl.t('fs.common.update'),
						clear: intl.t('fs.common.clear'),
						month: intl.t('fs.common.month'),
						year: intl.t('fs.common.year')
					},
					dateFormat
				},
				fields: [
					{
						name: 'from',
						fieldOptions : { isFromDate : true },
						fields: []
					},
					{
						name: 'to',
						fieldOptions : { isFromDate : false },
						fields: []
					}
				]
			}]
		}
	},

	'custom-dependent-date-range-field': (field, intl, config = {}, currentAccount) => {
		const dateFormat = helpdeskDateFormats[currentAccount.dateFormat],
			lastNextChoices = field.dateOnly ? CUSTOM_DATE_ONLY_TIME_FIELDS : CUSTOM_DATE_TIME_FIELDS;
		return {
			name: getName(field, config),
			label: field.label,
			optionValuePath: config?.optionValuePath || 'id',
			optionLabelPath: config?.optionLabelPath || 'label',
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'power-select-dependent-field',
			renderInPlace: true,
			disableCamelize: config.disableCamelize || false,
			editable: getEditable(field, config),
			required: field.required || field.requiredForAgents,
			fieldOptions: config?.fieldOptions || { allowClear: getEditable(field, config) },
			fieldClasses: 'created-at-field',
			getChoices: convertChoiceIdToString(field),
			fields: [
				//	Date Range for Select Time Period
				{
					id: `${getName(field, config)}_date_range`,
					name: `${getName(field, config)}_time_period`,
					label: intl.t('fs.common.choose_range'),
					placeholder: `${dateFormat} - ${dateFormat}`,
					editable: true,
					disableCamelize: config.disableCamelize || false,
					inputType: 'date-range-field',
					fieldOptions: {
						allowClear: false,
						// can be removed once intl addon is added in formserv addon
						translations: {
							cancel: intl.t('fs.common.cancel'),
							update: intl.t('fs.common.update'),
							clear: intl.t('fs.common.clear'),
							month: intl.t('fs.common.month'),
							year: intl.t('fs.common.year')
						},
						dateFormat
					},
					fields: [
						{
							name: 'from',
							fieldOptions: { isFromDate: true },
							fields: []
						},
						{
							name: 'to',
							fieldOptions: { isFromDate: false },
							fields: []
						}
					]
				},
				//	"In the last"
				{
					id: `${getName(field, config)}_last_date_range`,
					name: `${getName(field, config)}_${CUSTOM_DATE_OPERATORS.last}`,
					label: intl.t('fs.common.date.in_the_last'),
					placeholder: '',
					editable: true,
					renderInPlace: true,
					disableCamelize: true,
					inputType: 'power-select-dependent-field',
					fieldClasses: 'custom-dependent-dropdown-field',
					fields: [],
					optionValuePath : 'id',
					optionLabelPath : 'label',
					getChoices: A([...translatePaths(lastNextChoices, intl)])
				},
				//	"In the next"
				{
					id: `${getName(field, config)}_next_date_range`,
					name: `${getName(field, config)}_${CUSTOM_DATE_OPERATORS.next}`,
					label: intl.t('fs.common.date.in_the_next'),
					placeholder: '',
					editable: true,
					renderInPlace: true,
					disableCamelize: true,
					inputType: 'power-select-dependent-field',
					fieldClasses: 'custom-dependent-dropdown-field',
					fields: [],
					optionValuePath : 'id',
					optionLabelPath : 'label',
					getChoices: A([...translatePaths(lastNextChoices, intl)])
				}
			]
		}
	},

	'date-range-field': (field, intl, config = {}, currentAccount) => {
		const dateFormat = helpdeskDateFormats[currentAccount.dateFormat];

		return {
			label: field.label || intl.t('fs.common.choose_range'),
			placeholder: field.fieldOptions?.placeholder || intl.t('fs.common.choose_range'),
			name: getName(field, config),
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			editable: getEditable(field, config),
			disableCamelize: config.disableCamelize || false,
			required: field.required || field.requiredForAgents,
			inputType: 'date-range-field',
			defaultField: field.defaultField,
			fieldOptions: {
				allowClear: getEditable(field, config),
				dateFormat
			},
			fields: [
				{
					name: 'from',
					fieldOptions : { isFromDate : true },
					fields: []
				},
				{
					name: 'to',
					fieldOptions : { isFromDate : false },
					fields: []
				}
			]
		}
	},

	'date-time-field': (field, intl, config, currentAccount) => {
		const dateFormat = helpdeskDateFormats[currentAccount.dateFormat];

		return {
			name: getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			editable: getEditable(field, config),
			required: field.required || field.requiredForAgents,
			disableCamelize: config.disableCamelize || false,
			inputType: 'date-time-split-field',
			defaultField: field.defaultField,
			placeholder: null,
			hint: config?.hint,
			fieldClasses: config?.fieldClasses || '',
			fieldOptions: {
				allowClear: getEditable(field, config),
				dateFormat,
				// TODO: fields builder cleanup necessary to pass argumets as a single object rather than arguments
				// this should be current user as it is given higher preference than current account
				// twentyFourHrFormat: currentUser.istwentyFourHrFormat,
				placeholder: {
					date: config?.fieldOptions?.placeholder?.date || dateFormat,
					time: config?.fieldOptions?.placeholder?.time || 'HH:MM'
				},
				minDate: config?.fieldOptions?.minDate
			}
		}
	},

	'date-field': (field, intl, config, currentAccount) => {
		const dateFormat = helpdeskDateFormats[currentAccount.dateFormat];

		return {
			name: getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			editable: getEditable(field, config),
			required: field.required || field.requiredForAgents,
			disableCamelize: config.disableCamelize || false,
			inputType: 'date-field',
			defaultField: field.defaultField,
			hint: config?.hint,
			placeholder: config?.fieldOptions?.placeholder || dateFormat,
			fieldOptions: {
				allowClear: getEditable(field, config),
				dateFormat
			}
		}
	},

	'auto-complete': (field, intl, config = {}, currentAccount) => {
		if(field.fieldType) {
			let defaultFieldConfig = DEFAULT_FIELD_CONFIG[field.fieldType];
			if (typeof defaultFieldConfig === 'function') {
				defaultFieldConfig = defaultFieldConfig({...config, currentAccount});
			}
			config = Object.assign({}, defaultFieldConfig, config);
			config.useLocationAutoCompleteAPI = currentAccount?.msp;
		}
		setLocationConfigForAutoComplete(field, config, null, config?.skipLocationCheck);

		return {
			name: getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'auto-complete',
			defaultField: field.defaultField,
			editable: getEditable(field, config),
			link: config?.link || field.lookupConfig?.link,
			placeholder: config?.placeholder || field?.placeholder || intl.t('fs.common.search'),
			optionTargetPath: config?.optionTargetPath || 'results',
			optionLabelPath: config?.optionLabelPath || 'value',
			renderInPlace: true,
			hint: config?.hint,
			disableCamelize: config.disableCamelize || false,
			required: field.required || field.requiredForAgents,
			fieldOptions: config?.fieldOptions || {
				multiple: true,
				creatable: false,
			},
			fieldClasses: config?.fieldClasses || '',
			customLookup: config?.customLookup
		};
	},

	'checkbox-group': (field, intl, config = {}) => {
		return {
			name: getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'checkbox-group',
			defaultField: field.defaultField,
			editable: getEditable(field, config),
			optionLabelPath: config?.optionLabelPath || 'value',
			optionValuePath: config?.optionValuePath || 'id',
			disableCamelize: config.disableCamelize || false,
			required: field.required || field.requiredForAgents,
			getChoices: convertChoiceIdToString(field),
			fieldClasses: config?.fieldClasses || '',
		};
	},

	'checkbox-field': (field, intl, config = {}) => {
		return {
			name: config?.name || getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'checkbox-field',
			defaultField: field.defaultField,
			editable: getEditable(field, config),
			required: field.required || field.requiredForAgents,
			disableCamelize: config.disableCamelize || false,
			fieldClasses: config?.fieldClasses || '',
		};
	},

	'textarea-field': (field, intl, config = {}) => {
		return {
			name: config?.name || getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'textarea-field',
			defaultField: field.defaultField,
			hint: config?.hint,
			placeholder: config?.placeholder || field?.placeholder,
			editable: getEditable(field, config),
			disableCamelize: config.disableCamelize || false,
			isMiniPara: field.fieldOptions?.mini_para_field,
			maxChar: field.fieldOptions?.mini_para_field ? config?.fieldConfig?.custom_paragraph?.miniParaMaxChar : null,
			required: field.required || field.requiredForAgents,
			fieldClasses: config?.fieldClasses || '',
			fieldOptions: config?.fieldOptions || {},
		};
	},

	'text-field': (field, intl, config = {}) => {
		return {
			name: config?.name || getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'text-field',
			defaultField: field.defaultField,
			placeholder: config?.placeholder || field?.placeholder,
			hint: config?.hint,
			editable: getEditable(field, config),
			disableCamelize: config.disableCamelize || false,
			required: field.required || field.requiredForAgents,
			fieldClasses: config?.fieldClasses || '',
			isNumberField: field.fieldType === 'custom_number',
			isDecimalField: field.fieldType === 'custom_decimal'
		};
	},

	'number-field': (field, intl, config = {}) => {
		return {
			name: config?.name || getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'number-field',
			defaultField: field.defaultField,
			hint: config?.hint,
			placeholder: config?.placeholder || field?.placeholder,
			editable: getEditable(field, config),
			disableCamelize: config.disableCamelize || false,
			required: field.required || field.requiredForAgents,
			fieldClasses: config?.fieldClasses || '',
		};
	},

	'url-field': (field, intl, config = {}) => {
		return {
			name: getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'url-field',
			defaultField: field.defaultField,
			hint: config?.hint,
			placeholder: config?.placeholder || field?.placeholder,
			editable: getEditable(field, config),
			disableCamelize: config.disableCamelize || false,
			required: field.required || field.requiredForAgents,
			fieldClasses: config?.fieldClasses || '',
		}
	},

	'multi-select-dropdown-field': (field, intl, config = {}, currentAccount, fields, locationsService) => {
		setLocationConfig(field, config, locationsService);
		return {
			name: getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'multi-select-dropdown-field',
			defaultField: field.defaultField,
			editable: getEditable(field, config),
			optionLabelPath: config?.optionLabelPath || 'value',
			optionValuePath: config?.optionValuePath || 'id',
			placeholder: config?.placeholder || field?.placeholder || intl.t('fs.form.dropdown.select'),
			fieldOptions: config?.fieldOptions || { allowClear: getEditable(field, config) },
			renderInPlace: true,
			hint: config?.hint,
			disableCamelize: config.disableCamelize || false,
			required: field.required || field.requiredForAgents,
			getChoices: config.getChoices || convertChoiceIdToString(field),
			fieldClasses: config?.fieldClasses || '',
		};
	},

	'power-select-field': (field, intl, config = {}, currentAccount, fields, locationsService) => {
		if(field.switchToAutocomplete) {
			return buildFBAutocompleteSchema({fieldMap, field, intl, config, currentAccount, fields, locationsService});
		}

		setLocationConfig(field, config, locationsService);
		if(field.fieldType === 'default_workspace' && config.placeholder){
			config.placeholder = intl.t(config.placeholder);
		}
		return {
			name: getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'power-select-field',
			defaultField: field.defaultField,
			editable: getEditable(field, config),
			optionLabelPath: config?.optionLabelPath || 'value',
			optionValuePath: config?.optionValuePath || 'id',
			placeholder: config?.placeholder || field?.placeholder || intl.t('fs.form.dropdown.select'),
			fieldOptions: config?.fieldOptions || { allowClear: getEditable(field, config) },
			renderInPlace: true,
			hint: config?.hint,
			searchEnabled: getSearchEnabled(field, config),
			disableCamelize: config.disableCamelize || false,
			required: field.required || field.requiredForAgents,
			getChoices: config.getChoices || convertChoiceIdToString(field),
			fieldClasses: config?.fieldClasses || '',
		};
	},

	'tree-view-select-field': (field, intl, config = {}) => {
		return {
			name: getName(field, config),
			label: field.label,
			inputType: 'render-component',
			position: getPosition(field, config),
			fieldOptions: {
				componentPath: 'ui-components/form-fields/tree-view-select-field',
				allowClear: getEditable(field, config)
			},
			showDropdown: true,
			showTreeViewToggleBtn: true,
			placeholder: config?.placeholder || field?.placeholder || intl.t('fs.form.dropdown.select'),
			renderInPlace: true,
			searchEnabled: getSearchEnabled(field, config),
			optionLabelPath: config?.optionLabelPath || 'value',
			optionValuePath: config?.optionValuePath || 'id',
			required: field.required || field.requiredForAgents,
			getChoices: config.getChoices || convertChoiceIdToString(field),
			fieldClasses: config?.fieldClasses || 'tree-view-select-field'
		}
	},

	'static-rich-text-field': (field, intl, config = {}) => {
		return {
			name: getName(field, config),
			label: htmlSafe(field.content? unescapeAndSanitize([field.content, SANITIZE_OPTIONS]) : field.content),
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'static-rich-text-field',
			visible: field.displayedToAgents,
			hint: config?.hint,
			disableCamelize: config.disableCamelize || false,
			fieldClasses: config?.fieldClasses || '',
		};
	},

	'power-select-dependent-field-child': (field, intl, config = {}, currentAccount, fields, locationsService) => {
		setLocationConfig(field, config, locationsService);
		return {
			name: getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			inputType: 'power-select-dependent-field',
			defaultField: field.defaultField,
			editable: getEditable(field, config),
			required: field.required || field.requiredForAgents,
			optionLabelPath: config?.optionLabelPath || 'label',
			optionValuePath: config?.optionValuePath || 'value',
			placeholder: config?.placeholder || field?.placeholder || intl.t('fs.form.dropdown.select'),
			fieldOptions: config?.fieldOptions || { allowClear: getEditable(field, config) },
			renderInPlace: true,
			hint: config?.hint,
			disableCamelize: config.disableCamelize || false,
			getChoices: config.getChoices || convertChoiceIdToString(field),
			fieldClasses: config?.fieldClasses || '',
			fields: [],
		};
	},

	'power-select-dependent-field': (field, intl, config = {}) => {
		const { level1, level2, level3 } = nestedBuilder.constructNestedFieldChoices(field.choices, {
			level1: [],
			level2: [],
			level3: []
		}, intl, config);

		const dependentFieldNames = [getName(field.nestedFields[0], config, field), getName(field.nestedFields[1], config, field)];

		return {
			name: getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			getChoices: A(level1),
			inputType: 'power-select-dependent-field',
			defaultField: field.defaultField,
			optionLabelPath: config?.optionLabelPath || 'label',
			optionValuePath: config?.optionValuePath || 'value',
			placeholder: config?.placeholder || field?.placeholder || intl.t('fs.form.dropdown.select'),
			fieldOptions: config?.nestedFieldLevelOne?.fieldOptions || { allowClear: getEditable(field, config) },
			editable: getEditable(field, config),
			renderInPlace: true,
			hint: config?.hint,
			disableCamelize: config.disableCamelize || false,
			required: field.required || field.requiredForAgents,
			fieldClasses: config?.nestedFieldLevelOne?.fieldClasses || 'nested-parent-field',
			requiredForClosure: field.requiredForClosure,
			isNested: true, // this is to help form-serv differenciate between section children vs nested field children
			fields: dependentFieldNames[0] ? [
				{
					name: dependentFieldNames[0],
					inputType: 'power-select-dependent-field',
					defaultField: field.defaultField,
					allowNull: config.allowNull || false,
					getChoices: A(level2),
					optionLabelPath: config?.optionLabelPath || 'label',
					optionValuePath: config?.optionValuePath || 'value',
					placeholder: config?.placeholder || field?.placeholder || intl.t('fs.form.dropdown.select'),
					fieldOptions: config?.nestedFieldLevelTwo?.fieldOptions || { allowClear: getEditable(field, config) },
					editable: getEditable(field, config),
					renderInPlace: true,
					disableCamelize: config.disableCamelize || false,
					required: field.required || field.requiredForAgents, // passing down parent validation to child level
					fieldClasses: config?.nestedFieldLevelTwo?.fieldClasses || 'nested-first-level',
					label: field.nestedFields[0]?.label,
					requiredForClosure: field.requiredForClosure,
					isNested: true,
					fields: dependentFieldNames[1] ? [
						{
							name: dependentFieldNames[1],
							inputType: 'power-select-dependent-field',
							defaultField: field.defaultField,
							allowNull: config.allowNull || false,
							getChoices: A(level3),
							optionLabelPath: config?.optionLabelPath || 'label',
							optionValuePath: config?.optionValuePath || 'value',
							placeholder: config?.placeholder || field?.placeholder || intl.t('fs.form.dropdown.select'),
							fieldOptions: config?.nestedFieldLevelThree?.fieldOptions || { allowClear: getEditable(field, config) },
							editable: getEditable(field, config),
							renderInPlace: true,
							disableCamelize: config.disableCamelize || false,
							required: field.required || field.requiredForAgents, // passing down parent validation to child level
							fieldClasses: config?.nestedFieldLevelThree?.fieldClasses || 'nested-second-level',
							label: field.nestedFields[1]?.label,
							requiredForClosure: field.requiredForClosure,
							isNested: true,
							fields: []
						}
					] : []
				}
			] : [],
			isNestedField: true // This property will not be used by form serv add on but used in application to differentiate between nested field and other fields which has inputType 'power-select-dependent-field'
		}
	},

	'section-field': (field, intl, config = {}, currentAccount, fields, locationsService) => {

		// `ticket_fields_id`s' of the fields inside all sections
		const getSectionFieldIds = (field2) => {
			let fieldIdsOfAllSections = [].concat(...field2.sections.map((s) => s.ticket_field_ids));
			let uniqueFields =  [...new Set(fieldIdsOfAllSections)];
			return uniqueFields;
		}


		const buildFields = (field3) => {
			let res = [];

			const buildSubField = (field4) => {
				let fieldType = config.defaultFieldMap[field4.fieldType];

				if(field4.lookupConfig?.data_source && LOOKUP_DATA_SOURCE_MAP[field4.lookupConfig.data_source] === 'locations') {
					fieldType = 'auto-complete';
				}
				
				// Here name is set to undefined as we have to overwrite the name value if we have any in config 
				// since we dont want parent name config to set to the section fields
				let _config = {disableCamelize: true, name: undefined};

				if (fieldType === 'power-select-field') {
					// NOTE: `power-select-field` (custom_dropdown) inside a section
					// has to be set as `power-select-dependent-field`(nested_field) in order to work
					fieldType = 'power-select-dependent-field-child';
				}
				else if (fieldType === 'multi-select-dropdown-field') {
					_config = { optionValuePath: 'value' };
				}
				else if (fieldType === 'date-time-field') {
					fieldType = field4.dateOnly ? 'date-field' : 'date-time-field';
				}

				if (field4.fieldType?.includes('lookup') && config.fieldConfig) {
					_config = {
						..._config,
						...config.fieldConfig[field4.fieldType]
					};
				}

				return fieldMap[fieldType](field4, intl, { ...config, ..._config }, currentAccount, fields, locationsService);
			};

			let fieldIdsInSections = getSectionFieldIds(field3);
			let fieldsInSections = fields.filter(item => fieldIdsInSections.includes(parseInt(item.id)));
			fieldsInSections.forEach((fieldInSec) => {
				const skipRendering = config.excludedFields?.includes(fieldInSec.fieldType);
				if(!skipRendering) {
					let subField = buildSubField(fieldInSec);

					subField.id = fieldInSec.id; // mandatory
					subField.requiredForClosure = fieldInSec.requiredForClosure;
					subField.sectionParent = getName(field, config);
					res.push(subField);
				}
			});

			return res;
		};

		return {
			name: getName(field, config),
			label: field.label,
			allowNull: config.allowNull || false,
			position: getPosition(field, config),
			getChoices: buildSectionFieldChoices(field),
			inputType: 'power-select-dependent-field',
			optionLabelPath: config?.optionLabelPath || 'label',
			optionValuePath: config?.optionValuePath || 'value',
			placeholder: config?.placeholder || intl.t('fs.form.dropdown.select'),
			fieldOptions: config?.nestedFieldLevelOne?.fieldOptions || { allowClear: getEditable(field, config) },
			editable: getEditable(field, config),
			renderInPlace: true,
			defaultField: field.defaultField,
			disableCamelize: config.disableCamelize || false,
			required: field.required || field.requiredForAgents,
			fieldClasses: config?.nestedFieldLevelOne?.fieldClasses || 'section-parent-field',
			isSectionField: true,
			fields: buildFields(field)
		};
	}
};

export default function fieldsBuilder(fields = [], intl, currentAccount, currentUser, agentsGroups, locationsService, callback) {
		if(!callback || !fields) {
				assert("Please pass callback, callback formType to ViewQueryForm and form fields should be present to render forms");
		}

		return { fields: callback(fields, intl, fieldMap, currentAccount, currentUser, agentsGroups, locationsService) };
}

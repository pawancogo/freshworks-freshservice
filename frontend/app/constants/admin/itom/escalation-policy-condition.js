import { dateFieldConfig } from 'freshservice/constants/common/form-callbacks/list';

const CONDITION_MATCH = {
	ALL: 1,
	ANY: 2
}
const CONDITION_MATCH_OPTIONS = (intl) => (
	[
		{ id: CONDITION_MATCH.ALL, value: intl.t('fs.oncall_schedule.ep.show.condition.match1')},
		{ id: CONDITION_MATCH.ANY, value: intl.t('fs.oncall_schedule.ep.show.condition.match2') }
	]
)
// Here values are in string format because they are key in `CONDITION_OPERATORS`
const OPERATORS = {
	IS: '0',
	IS_NOT: '1',
	INCLUDES: '2',
	DOES_NOT_INCLUDE: '3',
	CONTAINS: '4',
	DOES_NOT_CONTAIN: '5',
	IS_EMPTY: '6',
	IS_NOT_EMPTY: '7',
};

const CONDITION_COUNT = {
	min: 1,
	max: 10
}

const CONDITION_OPERATOR_OPTIONS = (intl) => (
	{
		[OPERATORS.IS]: {id: +OPERATORS.IS, label: intl.t("fs.oncall_schedule.ep.show.condition.operators.is")},
		[OPERATORS.IS_NOT]: {id: +OPERATORS.IS_NOT, label: intl.t("fs.oncall_schedule.ep.show.condition.operators.is_not")},

		[OPERATORS.IS_EMPTY]: {id: +OPERATORS.IS_EMPTY, label: intl.t("fs.oncall_schedule.ep.show.condition.operators.is_empty")},
		[OPERATORS.IS_NOT_EMPTY]: {id: +OPERATORS.IS_NOT_EMPTY, label: intl.t("fs.oncall_schedule.ep.show.condition.operators.is_not_empty")},

		[OPERATORS.INCLUDES]: {id: +OPERATORS.INCLUDES, label: intl.t("fs.oncall_schedule.ep.show.condition.operators.includes")},
		[OPERATORS.DOES_NOT_INCLUDE]: {id: +OPERATORS.DOES_NOT_INCLUDE, label: intl.t("fs.oncall_schedule.ep.show.condition.operators.does_not_include")},

		[OPERATORS.CONTAINS]: {id: +OPERATORS.CONTAINS, label: intl.t("fs.oncall_schedule.ep.show.condition.operators.contains")},
		[OPERATORS.DOES_NOT_CONTAIN]: {id: +OPERATORS.DOES_NOT_CONTAIN, label: intl.t("fs.oncall_schedule.ep.show.condition.operators.does_not_contain")},

	}
)

const MODULE_NAMES = {
	ticket: 'ticket',
};

const FIELD_TYPE_OPERATORS_MAP = {
	'power-select-field': {
		[OPERATORS.IS]: 'power-select-field',
		[OPERATORS.IS_NOT]: 'power-select-field',
	},
	'auto-complete': {
		[OPERATORS.INCLUDES]: 'auto-complete',
		[OPERATORS.DOES_NOT_INCLUDE]: 'auto-complete',
	},
	'textarea-field': {
		[OPERATORS.CONTAINS]: 'textarea-field',
		[OPERATORS.DOES_NOT_CONTAIN]: 'textarea-field',
	},
	'text-field': {
		[OPERATORS.IS]: 'text-field',
		[OPERATORS.IS_NOT]: 'text-field',
		[OPERATORS.CONTAINS]: 'text-field',
		[OPERATORS.DOES_NOT_CONTAIN]: 'text-field',
	},
	'multi-select-dropdown-field': {
		[OPERATORS.IS]: 'power-select-field',
		[OPERATORS.IS_NOT]: 'power-select-field',
		[OPERATORS.INCLUDES]: 'multi-select-dropdown-field',
		[OPERATORS.DOES_NOT_INCLUDE]: 'multi-select-dropdown-field',
	},
	'multi-select-dropdown-field-with-empty': {
		[OPERATORS.IS_EMPTY]: null,
		[OPERATORS.IS_NOT_EMPTY]: null,
		[OPERATORS.INCLUDES]: 'multi-select-dropdown-field',
		[OPERATORS.DOES_NOT_INCLUDE]: 'multi-select-dropdown-field',
	},
	'power-select-dependent-field': {
		[OPERATORS.IS]: 'power-select-dependent-field',
		[OPERATORS.IS_NOT]: 'power-select-dependent-field',
	},
	'number-field': {
		[OPERATORS.IS]: 'number-field',
		[OPERATORS.IS_NOT]: 'number-field',
	},
	'date-time-field': {
		[OPERATORS.IS]: 'date-time-field',
		[OPERATORS.IS_NOT]: 'date-time-field',
	},
	'checkbox-field': {
		[OPERATORS.IS]: 'power-select-field',
		[OPERATORS.IS_NOT]: 'power-select-field',
	},
};

const PROPERTY_VALUE_FIELD_TYPE_MAP = {
	[MODULE_NAMES.ticket]: {
		//Default field_type starts here
		default_priority: 'multi-select-dropdown-field',
		default_status: 'multi-select-dropdown-field',
		default_urgency: 'multi-select-dropdown-field',
		default_impact: 'multi-select-dropdown-field',
		default_tags: 'auto-complete',
		default_source: 'multi-select-dropdown-field',
		default_category: 'power-select-dependent-field',
		default_subject: 'text-field',
		default_ticket_type: 'power-select-field',
		//default_dependent_date_range: 'date-time-field', //created_at

		//Custom field_type starts here
		//custom_checkbox: 'checkbox-field',
		//custom_content: 'static-rich-text-field',
		//custom_date: 'date-time-field',
		//custom_decimal: 'text-field',
		custom_dropdown: 'multi-select-dropdown-field',
		//custom_lookup: 'auto-complete',
		//custom_multi_lookup: 'auto-complete',
		custom_multi_select_dropdown: 'multi-select-dropdown-field',
		//custom_number: 'text-field',
		//custom_paragraph: 'textarea-field',
		custom_text: 'text-field',
		nested_field: 'power-select-dependent-field',
	},
};

const VALUE_CHECKBOX_FIELD_OPTIONS = (intl) => [
	{ id: true, value: intl.t('fs.common.selected') },
	{ id: false, value: intl.t('fs.common.unselected') },
];

const FIELD_TYPE_PLACEHOLDER_MAP = {
	'auto-complete': 'fs.common.placeholders.search',
	'power-select-field': 'fs.common.enter_or_select',
	'power-select-dependent-field': 'fs.common.enter_or_select',
	'multi-select-dropdown-field': 'fs.common.enter_or_select',
	'textarea-field': 'fs.form.froala.placeholder',
	'text-field': 'fs.form.froala.placeholder',
}

const DEFAULT_VALUE_FIELD_PROPS = (field, intl) => ({
	name: 'value',
	searchPlaceholder: intl.t('fs.common.placeholders.search'),
	placeholder: intl.t(FIELD_TYPE_PLACEHOLDER_MAP[field.inputType] || 'fs.common.enter_or_select'),
	fieldClasses: `value-field field-${field.name} ${field.fieldClasses}`,
	required: true,
});


const VALUE_FIELD_DEFAULT_VALUES = {
	'auto-complete': (field, intl) => ({
		...DEFAULT_VALUE_FIELD_PROPS(field, intl),
		fieldOptions: {
			initiallyOpened: field.autofocus,
			multiple: true,
			creatable: true,
		},
	}),
	'power-select-field': (field, intl) => ({
		...DEFAULT_VALUE_FIELD_PROPS(field, intl),
		searchEnabled: true,
		fieldOptions: {
			initiallyOpened: field.autofocus,
			allowClear: true,
		},
	}),
	'power-select-dependent-field': (field, intl) => ({
		...DEFAULT_VALUE_FIELD_PROPS(field, intl),
		searchEnabled: true,
		fieldOptions: {
			initiallyOpened: field.autofocus,
			allowClear: true,
		},
	}),
	'multi-select-dropdown-field': (field, intl) => ({
		...DEFAULT_VALUE_FIELD_PROPS(field, intl),
		searchEnabled: true,
		fieldOptions: {
			initiallyOpened: field.autofocus,
			multiple: true,
		},
	}),
	'text-field': (field, intl) => ({
		...DEFAULT_VALUE_FIELD_PROPS(field, intl),
		autofocus: field.autofocus,
		autocomplete: 'off',
	}),
	'textarea-field': (field, intl) => ({
		...DEFAULT_VALUE_FIELD_PROPS(field, intl),
		autofocus: field.autofocus,
		autocomplete: 'off',
	}),
	'date-time-field': (field, intl) => ({
		...DEFAULT_VALUE_FIELD_PROPS(field, intl),
		autofocus: field.autofocus,
		placeholder: null,
		autocomplete: 'off',
	}),
};

const ALLOWED_TICKET_TYPES = ['Incident', 'Major Incident'];
const EXCLUDED_STATUS_OPTIONS = [4, 5]; // [Resolved=4, Closed=5]

const FORM_CALLBACKS = {
	[MODULE_NAMES.ticket]: (
		options,
		fields,
		intl,
		fieldMap,
		currentAccount,
		currentUser,
		agentsGroups,
		locationsService
	) => {
		const formSchema = fields.map((field) => {
			let fieldConfig;

			if (field.fieldType in PROPERTY_VALUE_FIELD_TYPE_MAP.ticket) {
				const inputType = field.inputType;

				// get field config
				fieldConfig = fieldMap[inputType]?.(field, intl, {
					disableCamelize: true,
					...options,
					...field.labelOptions
				}, currentAccount, null, locationsService);

				switch (field.fieldType) {
					case 'default_ticket_type': {
						//We need to send type name to BE. Since ticket show gives type only in text.
						fieldConfig.optionValuePath = 'value';
						fieldConfig.optionLabelPath = 'label';

						fieldConfig.getChoices = fieldConfig.getChoices.filter((choice) =>
							ALLOWED_TICKET_TYPES.includes(choice.value)
						);
						fieldConfig.getChoices.forEach((choice) => {
							if (choice.value === 'Incident') {
								choice.label = intl.moduleName('incident', { capital: true });
							} else if (choice.value === 'Major Incident') {
								choice.label = intl.moduleName('major_incident', {
									capital: true,
								});
							}
						});
						break;
					}
					case 'default_status': {
						fieldConfig.getChoices = fieldConfig.getChoices.filter(
							(choice) => !EXCLUDED_STATUS_OPTIONS.includes(+choice.id)
						);
						break;
					}
					case 'default_tags': {
						fieldConfig.optionValuePath = 'value';
						fieldConfig.fieldOptions.hasDefaultChoices = true;
						break;
					}
					case 'default_source': {
						fieldConfig.getChoices = fieldConfig.getChoices.filter(
							(choice) => choice.visible
						);
						break;
					}
					case 'default_dependent_date_range': {
						// Ticket default field created_at
						fieldConfig = dateFieldConfig(fieldConfig, currentUser, intl);
						break;
					}
					case 'custom_date': {
						fieldConfig = dateFieldConfig(fieldConfig, currentUser, intl);
						fieldConfig.placeholder = intl.t('fs.form.dropdown.select');
						break;
					}
					case 'custom_checkbox': {
						fieldConfig.getChoices = VALUE_CHECKBOX_FIELD_OPTIONS(intl);
						break;
					}
					case 'custom_dropdown': {
						//If fieldtype is custom_dropdown, then send exact value instead of option id
						fieldConfig.optionValuePath = 'value';
						fieldConfig.optionLabelPath = 'label';
						break;
					}
					case 'custom_multi_select_dropdown': {
						//If fieldtype is custom_multi_select_dropdown, then send exact value instead of option id
						fieldConfig.optionValuePath = 'value';
						fieldConfig.optionLabelPath = 'label';
						break;
					}
				}
				const hasNoManageAbility = !currentUser.hasAbility('manage_schedules');

				fieldConfig.fieldOptions = {
					...fieldConfig.fieldOptions,
					...field.fieldOptions,
				};
				fieldConfig.autofocus = field.inputType === 'text-field' || (options.model.hasDirtyAttributes && !options.model.value?.length);
				const defaultValueFieldProps = VALUE_FIELD_DEFAULT_VALUES[inputType](
					fieldConfig,
					intl
				);
				return {
					...fieldConfig,
					...defaultValueFieldProps,
					editable: !hasNoManageAbility,
					fieldOptions: {
						...fieldConfig.fieldOptions,
						...defaultValueFieldProps.fieldOptions,
					},
				};
			}
		});
		return formSchema;
	},
};

export {
	CONDITION_OPERATOR_OPTIONS,
	MODULE_NAMES,
	FIELD_TYPE_OPERATORS_MAP,
	PROPERTY_VALUE_FIELD_TYPE_MAP,
	FORM_CALLBACKS,
	CONDITION_COUNT,
	CONDITION_MATCH_OPTIONS,
	CONDITION_MATCH,
};

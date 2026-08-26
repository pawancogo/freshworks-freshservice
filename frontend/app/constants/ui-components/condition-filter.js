import ENV from 'freshservice/config/environment';
import TimeUtil from 'freshservice/utils/time-util';
import moment from 'moment';

const CONDITION_OPERATORS = (intl) => ({
	text: [
		{
			value: 'is',
			text: intl.t('fs.common.module_views.advanced_view_query.operators.is'),
			valueFieldType: 'text-field'
		},
		{
			value: 'is_not',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.is_not'
			),
			valueFieldType: 'text-field'
		},
		{ value: 'contains', text: intl.t('fs.ams.rules.form.contains'), valueFieldType: 'text-field' },
		{
			value: 'does_not_contain',
			text: intl.t('fs.ams.rules.form.does_not_contains'),
			valueFieldType: 'text-field'
		},
		{ value: 'starts_with', text: intl.t('fs.surveys.operators.start_with'), valueFieldType: 'text-field' },
		{ value: 'ends_with', text: intl.t('fs.surveys.operators.end_with'), valueFieldType: 'text-field' },
		{
			value: 'is_empty',
			text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'),
		},
		{
			value: 'is_not_empty',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.is_not_empty'
			),
		},
	],
	paragraph: [
		{
			value: 'is',
			text: intl.t('fs.common.module_views.advanced_view_query.operators.is'),
			valueFieldType: 'text-field'
		},
		{
			value: 'is_not',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.is_not'
			),
			valueFieldType: 'text-field'
		},
		{ value: 'contains', text: intl.t('fs.ams.rules.form.contains'), valueFieldType: 'text-field'},
		{
			value: 'does_not_contain',
			text: intl.t('fs.ams.rules.form.does_not_contains'),
			valueFieldType: 'text-field'
		},
		{ value: 'starts_with', text: intl.t('fs.surveys.operators.start_with'), valueFieldType: 'text-field'},
		{ value: 'ends_with', text: intl.t('fs.surveys.operators.end_with'), valueFieldType: 'text-field'},
	],
	choicelist: [
		{
			value: 'is',
			text: intl.t('fs.common.module_views.advanced_view_query.operators.is'),
			valueFieldType: 'power-select-field'
		},
		{
			value: 'is_not',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.is_not'
			),
			valueFieldType: 'power-select-field'
		},
		{
			value: 'includes',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.includes'
			),
			valueFieldType: 'multi-dropdown'
		},
		{
			value: 'does_not_include',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.does_not_include'
			),
			valueFieldType: 'multi-dropdown'
		},
		{
			value: 'is_empty',
			text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'),
		},
		{
			value: 'is_not_empty',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.is_not_empty'
			),
		},
	],
	dropdown: [
		{
			value: 'is',
			text: intl.t('fs.common.module_views.advanced_view_query.operators.is'),
			valueFieldType: 'power-select-field'
		},
		{
			value: 'is_not',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.is_not'
			),
			valueFieldType: 'power-select-field'
		},
		{
			value: 'includes',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.includes'
			),
			valueFieldType: 'multi-dropdown'
		},
		{
			value: 'does_not_include',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.does_not_include'
			),
			valueFieldType: 'multi-dropdown'
		},
		{
			value: 'is_empty',
			text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'),
		},
		{
			value: 'is_not_empty',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.is_not_empty'
			),
		},
	],
	dropdown_blank: [
		{
			value: 'is',
			text: intl.t('fs.common.module_views.advanced_view_query.operators.is'),
			valueFieldType: 'power-select-field'
		},
		{
			value: 'is_not',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.is_not'
			),
			valueFieldType: 'power-select-field'
		},
		{
			value: 'includes',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.includes'
			),
			valueFieldType: 'multi-dropdown'
		},
		{
			value: 'does_not_include',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.does_not_include'
			),
			valueFieldType: 'multi-dropdown'
		},
		{
			value: 'is_empty',
			text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'),
		},
		{
			value: 'is_not_empty',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.is_not_empty'
			),
		},
	],
	nestedlist: [
		{
			value: 'is',
			text: intl.t('fs.common.module_views.advanced_view_query.operators.is'),
		},
		{
			value: 'is_not',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.is_not'
			),
		},
		{
			value: 'includes',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.includes'
			),
		},
		{
			value: 'does_not_include',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.does_not_include'
			),
		},
		{
			value: 'is_empty',
			text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'),
		},
		{
			value: 'is_not_empty',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.is_not_empty'
			),
		},
	],
	number: [
		{
			value: 'is',
			text: intl.t('fs.common.module_views.advanced_view_query.operators.is'),
			valueFieldType: 'number-field'
		},
		{
			value: 'is_not',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.is_not'
			),
			valueFieldType: 'number-field'
		},
		{
			value: 'greater_than_or_eql',
			text: intl.t(
				'fs.common.operators.greater_than_or_eql'
			),
			valueFieldType: 'number-field'
		},
		{
			value: 'less_than_or_eql',
			text: intl.t(
				'fs.common.operators.less_than_or_eql'
			),
			valueFieldType: 'number-field'
		}
	],
	date: [
		{
			value: 'is_in_the_range',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.between'
			),
			valueFieldType: 'date-range-field'
		},
	],
	checkbox: [
		{
			value: 'is',
			text: intl.t('fs.common.module_views.advanced_view_query.operators.is'),
			valueFieldType: 'power-select-field'
		},
	],
	multiselect_choicelist: [
		{
			value: 'includes',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.includes'
			),
			valueFieldType: 'multi-dropdown'
		},
		{
			value: 'does_not_include',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.does_not_include'
			),
			valueFieldType: 'multi-dropdown'
		},
		{
			value: 'is_empty',
			text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'),
			valueFieldType: 'multi-dropdown'
		},
		{
			value: 'is_not_empty',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.is_not_empty'
			),
			valueFieldType: 'multi-dropdown'
		},
	],
	ws_operator_list: [
		{
			value: 'includes',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.includes'
			),
			valueFieldType: 'multi-dropdown'
		},
		{
			value: 'does_not_include',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.does_not_include'
			),
			valueFieldType: 'multi-dropdown'
		},
	],
	choicelist_not_empty: [
		{
			value: 'is',
			text: intl.t('fs.common.module_views.advanced_view_query.operators.is'),
			valueFieldType: 'power-select-field'
		},
		{
			value: 'is_not',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.is_not'
			),
			valueFieldType: 'power-select-field'
		},
		{
			value: 'includes',
			text: intl.t(
				'fs.common.module_views.advanced_view_query.operators.includes'
			),
			valueFieldType: 'multi-dropdown'
		},
		{
			value: 'does_not_include',
			text: intl.t(
				'fs.oncall_schedule.ep.show.condition.operators.does_not_include'
			),
			valueFieldType: 'multi-dropdown'
		}
	]
});

const FIELD_NAME_TO_PATH_MAP = {
	'department_id' : 'departments',
	'department_ids' : 'departments',
	'requester_id': 'requesters',
	'reporting_manager_id': 'requesters',
	'tags': 'tags',
	'owner_id': 'agents',
	'group_id': 'agent_groups',
	'requested_parent_catalog_item': 'catalog_items'
}

const SEARCHABLE_FIELDS = {
	ticket: [
		'agent',
		'department_id',
		'department_ids',
		'requester_id',
		'reporting_manager_id',
		'requested_parent_catalog_item'
	]
};

const LOOKUP_FIELD_TYPES = [
	'custom_lookup_bigint',
	'custom_multi_lookup',
	'custom_lookup',
];

const HIDDEN_FIELDS = ['content', 'html_paragraph'];

const NO_VALUE_OPS_LIST = ['is_empty', 'is_not_empty'];

const USER_FIELD_TYPE_MAP = {
	default_phone: 'text',
	default_mobile: 'text',
	default_email: 'text',
	custom_phone_number: 'text',
	default_department_head: 'checkbox',
	default_change_department_head: 'checkbox',
	default_vip_user: 'checkbox',
	custom_checkbox: 'checkbox',
	custom_url: 'text',
	custom_decimal: 'number',
	custom_number: 'number',
	default_requester: 'choicelist_not_empty',
	default_ticket_type: 'choicelist_not_empty',
}

const MULTI_DROPDOWN_FIELD_TYPES = [ 'custom_multi_select_dropdown', 'custom_multi_lookup' ];

const NON_EMPTY_FIELDS = ['default_approval_status' ,'default_source', 'default_status', 'default_urgency', 'default_impact', 'default_priority']

const getCheckboxOptions = (intl) => ([
	{ value: intl.t('fs.common.selected'), id: 'selected' },
	{ value: intl.t('fs.common.unselected'), id: 'not_selected' }
]);

const getDomType = (fieldObj) => {
	if(MULTI_DROPDOWN_FIELD_TYPES.includes(fieldObj.fieldType) || fieldObj.fieldType === 'multiselect_choicelist') {
		return 'multiselect_choicelist';
	}
	if(NON_EMPTY_FIELDS.includes(fieldObj.fieldType)) {
		return 'choicelist_not_empty';
	}
	if(USER_FIELD_TYPE_MAP[fieldObj.fieldType]) {
		return USER_FIELD_TYPE_MAP[fieldObj.fieldType];
	}
	return fieldObj.domType;
}

const getConfigByOperator = (fieldObj, condition, module, intl, workspaceId) => {
	const domType = getDomType(fieldObj);
	const conditionChoices = CONDITION_OPERATORS(intl)[domType];

	const operator = conditionChoices.find(
		(choice) => choice.value === condition
	);

	const selectedFieldChoice = fieldObj.selectedFieldChoice[0];

	const updatedField = {
		...fieldObj,
		conditionName : operator.value,
		selectedConditionChoice: [{ ...operator }],
		fieldVal: undefined,
		valueFieldType: !NO_VALUE_OPS_LIST.includes(condition) ? operator.valueFieldType : undefined,
		multiple: operator.valueFieldType === 'multi-dropdown',
		domType: domType
	}

	let path;
	if(updatedField.valueFieldType) {
		if(SEARCHABLE_FIELDS[module].includes(selectedFieldChoice.name)) {
			const wsQuery = selectedFieldChoice.name === 'requested_parent_catalog_item' ? `?workspace_id=${workspaceId}` : '';
			path = `api/_/search/autocomplete/${FIELD_NAME_TO_PATH_MAP[updatedField.fieldName]}${wsQuery}`;
			updatedField.valueFieldType = 'auto-complete'
		}
		else if(LOOKUP_FIELD_TYPES.includes(selectedFieldChoice.field_type)) {
			path = `lookup_choices?field_name=${selectedFieldChoice.value}&module=${module}&workspace_id=${workspaceId}`;
			updatedField.valueFieldType = 'auto-complete'
		}
		else if(selectedFieldChoice.field_type === 'default_requester') {
			path = 'search/autocomplete/requesters';
			updatedField.valueFieldType = 'auto-complete';
		}
	}

	if (updatedField.valueFieldType === 'auto-complete') {
		const hostURL = ENV.environment === 'development' ? ENV.APP.hostURL : '';
		updatedField.url = `${hostURL}/${path}`;
	}
	return updatedField;
}

const getConfigByFieldName = (fieldObj, choices, fieldName) => {
	const choice = choices.find(
			(choice) => choice.value === fieldName
		);
	if(choice) {
		const updatedField = {
			...(fieldObj || {}),
			fieldName: choice.value,
			selectedFieldChoice: [{ ...choice, text: `${fieldObj.selectedParentField.label}.${choice.label}`}],
			conditionName: '',
			selectedConditionChoice: [],
			fieldVal: '',
			dateFieldConfig: choice.dateFieldConfig,
			domType: choice.dom_type,
			fieldType: choice.field_type,
			dataSource: choice.data_source,
			errorMessage: ''
		};	
		return updatedField;
	}
}

const ALL_OR_ANY_OPTIONS = [
	{ id: 'all', labelKey: 'fs.assignment_policies.condition_filter.match_all' },
	{ id: 'any', labelKey: 'fs.assignment_policies.condition_filter.match_any' }
];

const processValueByField = (field, domType, meta, momentService) => {
	switch (domType) {
		case 'date': {
			const from = TimeUtil.getISOFormat({
				date: moment(field.value[0]).format('YYYY-MM-DD'),
				momentService
			});
			const to = TimeUtil.getISOFormat({
				date:  moment(field.value[1]).format('YYYY-MM-DD'),
				momentService
			});
			return { from, to };
		}
		case 'requester':
		case 'dropdown_blank':
		case 'choicelist_not_empty':
		case 'choicelist':
		case 'multiselect_choicelist': {
			const dataSource = field.data_source || field.name;
			if(Array.isArray(field.value)) {
				const selected = [];
				field.value.forEach(val => {
					if(meta[dataSource][val]) {
						selected.push({ id: val, value: meta[dataSource][val] });
					}
				});
				return selected;
			}
			return field.value && meta[dataSource][field.value] ? { id: field.value, value: meta[dataSource][field.value] } : undefined;
		}
		case 'checkbox':
			return field.operator;
		default:
			return field.value;
	}
};

const getValueByField = (field) => {
	switch (field.domType) {
		case 'date': {
			const from = moment(field.fieldVal.from).format('DD MMM, YYYY');
			const to = moment(field.fieldVal.to).format('DD MMM, YYYY');
			return [from, to];
		}
		case 'requester':
		case 'dropdown_blank':
		case 'choicelist_not_empty':
		case 'choicelist':
		case 'multiselect_choicelist': {
			if(Array.isArray(field.fieldVal)) {
				return field.fieldVal.map(item => {
					if(typeof item === 'string') {
						return item;
					}
					return item.id?.toString();
				});
			}
			if(typeof field.fieldVal === 'string') {
				return field.fieldVal;
			}
			return field.fieldVal?.id?.toString();
		}
		case 'checkbox':
			return undefined;
		default:
			return field.fieldVal;
	}
}

export { CONDITION_OPERATORS, SEARCHABLE_FIELDS, LOOKUP_FIELD_TYPES, HIDDEN_FIELDS, NO_VALUE_OPS_LIST, getConfigByOperator, getConfigByFieldName, getCheckboxOptions, USER_FIELD_TYPE_MAP, ALL_OR_ANY_OPTIONS, getDomType, MULTI_DROPDOWN_FIELD_TYPES, processValueByField, getValueByField };

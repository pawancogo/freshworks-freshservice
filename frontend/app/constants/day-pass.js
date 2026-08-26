import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	DEFAULT_COLUMN_WIDTH: 100,
	TABLE_COLUMN_WIDTHS: {
		actor_name: 120,
		timestamp: 120,
		action: 60,
		content: 150,
	},

	FIXED_COLS_DRAG_HANDLE_COLUMN: {
		...DEFAULT_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		hidden: true,
	},

	CELL_COMPONENTS_MAP: {
		actor_name: 'admin/day-pass/activities/name-email-cell',
		timestamp:
			'ui-components/ember-table-wrapper/common-cell-components/default-cell',
		action:
			'ui-components/ember-table-wrapper/common-cell-components/status-badge-cell',
		content:
			'ui-components/ember-table-wrapper/common-cell-components/default-cell',
	},
	DEFAULT_CHECKBOX_COLUMN: {
		...DEFAULT_TABLE_CONFIG.DEFAULT_CHECKBOX_COLUMN,
		hidden: true,
	},
	PRESERVE_VALUE_PATH: true
};

const HEADERS = (intl) => {
	return [
		{
			label: intl.t('fs.common.agents'),
			key: 'actor',
			name: 'actor_name',
			id: 'actor_name',
			position: 1,
			selected: true,
			frozen: true,
		},
		{
			label: intl.t('fs.common.date.time'),
			key: 'createdAt',
			name: 'timestamp',
			id: 'timestamp',
			position: 2,
			selected: true,
			frozen: true,
		},
		{
			label: intl.t('fs.common.action'),
			key: 'action',
			name: 'action',
			id: 'action',
			position: 3,
			selected: true,
			frozen: true,
		},
		{
			label: intl.t('fs.day_pass_management.day_pass_details'),
			key: 'content',
			name: 'content',
			id: 'content',
			position: 4,
			selected: true,
			htmlFormatting: true,
			frozen: true,
		},
	];
};

const ACTION_BADGE_MAP = {
	Purchased: {
		value: 'fs.day_pass_management.purchased',
		type: 'info',
	},
	Consumed: {
		value: 'fs.day_pass_management.consumed',
		type: 'success',
	},
	Added: {
		value: 'fs.day_pass_management.added',
		type: 'grey',
	},
};

const DAY_PASS_DROPDOWN_FORM = {
	name: 'day-pass-form',
	formOptions: { class: 'ember-form' },
	fields: [
		{
			name: 'day_pass_amount',
			id: 'day_pass_amount',
			inputType: 'power-select-field',
			editable: true,
			optionValuePath: 'id',
			optionLabelPath: 'label',
			renderInPlace: true,
			fieldClasses: 'day-pass-dropdown',
		},
	],
};

const DAY_PASS_AUTO_RECHARGE_DROPDOWN_FORM = {
	name: 'day-pass-auto-recharge-form',
	formOptions: { class: 'ember-form' },
	fields: [
		{
			name: 'day_pass_auto_recharge_amount',
			id: 'day_pass_auto_recharge_amount',
			inputType: 'power-select-field',
			editable: true,
			optionValuePath: 'id',
			optionLabelPath: 'label',
			renderInPlace: true,
			fieldClasses: 'day-pass-dropdown auto-recharge-dropdown',
		},
	],
};

const FORM_SCHEMA = (intl, dateFormat, minDate, maxDate) => {
	return {
		name: 'Activities filter form',
		fields: [
			{
				name: 'activities_date_range_select',
				label: `${intl.t('fs.common.time_period')}:`,
				inputType: 'power-select-dependent-field',
				renderInPlace: true,
				editable: true,
				optionValuePath: 'id',
				optionLabelPath: 'label',
				placeholder: intl.t('fs.common.date.time_period'),
				getChoices: [
					{ id: 'all', label: intl.t('fs.common.date_range.all_time'), selected: true },
					{ id: 'today', label: intl.t('fs.common.date.today') },
					{ id: 'yesterday', label: intl.t('fs.common.date_range.since_yesterday') },
					{ id: 'week', label: intl.t('fs.common.date_range.last_no_of_days', { no_of_days: 7 }) },
					{ id: 'month', label: intl.t('fs.common.date_range.last_no_of_days', { no_of_days: 30 }) },
					{ id: 'quarter', label: intl.t('fs.common.date_range.last_no_of_days', { no_of_days: 90 }) },
					{ id: 'custom_range', label: intl.t('fs.common.date_range.from_specific_date'), dependentIds: { field: ['activities_custom_date'] }}
				],
				fields: [{
					id: 'activities_custom_date',
					placeholder: `${dateFormat} - ${dateFormat}`,
					name: 'activities_custom_date',
					editable: true,
					inputType: 'date-field',
					fieldOptions: {
						allowClear: false,
						positionClass: '',
						translations: {
							clear: intl.t('fs.common.clear'),
							month: intl.t('fs.common.month'),
							year: intl.t('fs.common.year')
						},
						dateFormat: dateFormat,
						minDate: minDate,
						maxDate: maxDate,
					},
				}]
			}
	]
	};
}

const DEFAULT_PAGE_SIZE = 20;

const DEFAULT_DATE_SELECT_VALUE = 'all';

export { TABLE_CONFIG, HEADERS, ACTION_BADGE_MAP, DAY_PASS_DROPDOWN_FORM, DAY_PASS_AUTO_RECHARGE_DROPDOWN_FORM, DEFAULT_PAGE_SIZE, FORM_SCHEMA, DEFAULT_DATE_SELECT_VALUE };

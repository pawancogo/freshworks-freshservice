import { STATUS_PAGE_VALIDATIONS_HASH } from 'freshservice/constants/admin/status-page/common';

const WIDGET_STYLES = {
	BANNER: 1,
	POP_UP: 2
}

const WIDGET_POSITIONS = {
	TOP: 1,
	BOTTOM: 2,
	TOP_RIGHT: 13,
	BOTTOM_LEFT: 14,
	BOTTOM_RIGHT: 15
}

const WIDGET_DEFAULT_COLORS = {
	TEXT_COLOR: '#ffffff',
	INCIDENT_BG_COLOR: '#ff9900',
	MAINTENANCE_BG_COLOR: '#2063e3'
}

const WIDGET_DEFAULT_POSITION = {
	[WIDGET_STYLES.BANNER]: WIDGET_POSITIONS.TOP,
	[WIDGET_STYLES.POP_UP]: WIDGET_POSITIONS.TOP_RIGHT
}

const WIDGET_DEFAULT_FIELDS = {
	style: WIDGET_STYLES.BANNER,
	'settings.position': WIDGET_POSITIONS.TOP,
	'settings.incident_text_color': WIDGET_DEFAULT_COLORS.TEXT_COLOR,
	'settings.incident_bg_color': WIDGET_DEFAULT_COLORS.INCIDENT_BG_COLOR,
	'settings.maintenance_text_color': WIDGET_DEFAULT_COLORS.TEXT_COLOR,
	'settings.maintenance_bg_color': WIDGET_DEFAULT_COLORS.MAINTENANCE_BG_COLOR
}

const POPUP_CLASS_MAPPING = {
	[WIDGET_POSITIONS.BOTTOM_LEFT]: 'popup-bottom-left',
	[WIDGET_POSITIONS.BOTTOM_RIGHT]: 'popup-bottom-right',
	[WIDGET_POSITIONS.TOP_RIGHT]: 'popup-top-right'
}

const WIDGET_FORM_VALIDATIONS = [
	{
		propertyName: 'name',
		validations: [
			{ type: STATUS_PAGE_VALIDATIONS_HASH.PRESENCE },
			{
				type: STATUS_PAGE_VALIDATIONS_HASH.MAX_LENGTH,
				options: [50],
			},
		],
	},
	{
		propertyName: 'settings.incident_text_color',
		validations: [{ type: STATUS_PAGE_VALIDATIONS_HASH.COLOR }],
	},
	{
		propertyName: 'settings.maintenance_text_color',
		validations: [{ type: STATUS_PAGE_VALIDATIONS_HASH.COLOR }],
	},
	{
		propertyName: 'settings.incident_bg_color',
		validations: [{ type: STATUS_PAGE_VALIDATIONS_HASH.COLOR }],
	},
	{
		propertyName: 'settings.maintenance_bg_color',
		validations: [{ type: STATUS_PAGE_VALIDATIONS_HASH.COLOR }],
	}
];

const WIDGET_STYLE_FIELDS_SCHEMA = {
	banner: {
		label: 'fs.common.position',
		optionValuePath: 'value',
		optionLabelPath: 'label',
		options: [
			{
				value: WIDGET_POSITIONS.TOP,
				label: 'fs.common.top',
			},
			{
				value: WIDGET_POSITIONS.BOTTOM,
				label: 'fs.common.bottom',
			},
		],
	},
	popup: {
		label: 'fs.common.position',
		optionValuePath: 'value',
		optionLabelPath: 'label',
		options: [
			{
				value: WIDGET_POSITIONS.TOP_RIGHT,
				label: 'fs.common.top_right',
			},
			{
				value: WIDGET_POSITIONS.BOTTOM_LEFT,
				label: 'fs.common.bottom_left',
			},
			{
				value: WIDGET_POSITIONS.BOTTOM_RIGHT,
				label: 'fs.common.bottom_right',
			}
		],
	}
}

const WIDGET_FORM_SCHEMA = {
	name: 'status-embed-widget-form',
	formOptions: { class: 'ember-form' },
	fields: [
		{
			name: 'name',
			label: 'fs.status_page.status_embeds.widget.name.label',
			placeholder: 'fs.status_page.status_embeds.widget.name.placeholder',
			inputType: 'text-field',
			editable: true,
			required: true,
			autocomplete: 'off',
		},
		{
			name: 'style',
			label: 'fs.status_page.status_embeds.widget.style.label',
			optionValuePath: 'id',
			optionLabelPath: 'value',
			inputType: 'radio-field',
			editable: true,
			getChoices: [
				{
					id: WIDGET_STYLES.BANNER,
					value: 'fs.status_page.status_embeds.widget.style.options.banner',
				},
				{
					id: WIDGET_STYLES.POP_UP,
					value: 'fs.status_page.status_embeds.widget.style.options.popup',
				}
			],
			fieldClasses: 'radio-group-fields-with-background embed-style-col2',
		},
		{
			name: 'position-field',
			inputType: 'render-component',
			fieldOptions: {
				componentPath: 'admin/status-page/embeds/widgets/form/position',
				config: WIDGET_STYLE_FIELDS_SCHEMA,
			},
			fields: [],
		},
		{
			name: 'incident_text_color',
			inputType: 'render-component',
			label: 'fs.status_page.status_embeds.widget.incident_text_color',
			placeholder: 'fs.common.placeholders.color_code',
			disableCamelize: true,
			required: true,
			fieldOptions: {
				componentPath: 'ui-components/color-input-field',
			},
			fields: [],
			fieldClass: 'settings'
		},
		{
			name: 'incident_bg_color',
			inputType: 'render-component',
			label: 'fs.status_page.status_embeds.widget.incident_bg_color',
			placeholder: 'fs.common.placeholders.color_code',
			disableCamelize: true,
			required: true,
			fieldOptions: {
				componentPath: 'ui-components/color-input-field',
			},
			fields: [],
			fieldClass: 'settings'
		},
		{
			name: 'maintenance_text_color',
			inputType: 'render-component',
			label: 'fs.status_page.status_embeds.widget.maintenance_text_color',
			placeholder: 'fs.common.placeholders.color_code',
			disableCamelize: true,
			required: true,
			fieldOptions: {
				componentPath: 'ui-components/color-input-field',
			},
			fields: [],
			fieldClass: 'settings'
		},
		{
			name: 'maintenance_bg_color',
			inputType: 'render-component',
			label: 'fs.status_page.status_embeds.widget.maintenance_bg_color',
			placeholder: 'fs.common.placeholders.color_code',
			disableCamelize: true,
			required: true,
			fieldOptions: {
				componentPath: 'ui-components/color-input-field',
			},
			fields: [],
			fieldClass: 'settings'
		}
	],
};

export {
	WIDGET_STYLES,
	WIDGET_POSITIONS,
	WIDGET_DEFAULT_COLORS,
	POPUP_CLASS_MAPPING,
	WIDGET_STYLE_FIELDS_SCHEMA,
	WIDGET_FORM_SCHEMA,
	WIDGET_FORM_VALIDATIONS,
	WIDGET_DEFAULT_POSITION,
	WIDGET_DEFAULT_FIELDS
}

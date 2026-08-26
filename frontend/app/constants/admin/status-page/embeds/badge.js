import svgJar from 'freshservice/helpers/svg-jar';
import { STATUS_PAGE_VALIDATIONS_HASH } from 'freshservice/constants/admin/status-page/common';

const BADGE_STYLES = {
	COMPACT: 1,
	HIGHLIGHTED: 2,
	TILE: 3,
};

const TILE_STYLES = {
	ONLY_LOGO: 1,
	LOGO_WITH_TEXT: 2,
};

const BADGE_DEFAULT_ROUNDED_VALUE = '4px';

const BADGE_DEFAULT_COLORS = {
	TEXT_COLOR: '#12344d',
};

const BADGE_STYLE_FIELDS_MAP = {
	[BADGE_STYLES.COMPACT]: ['name', 'style', 'settings.text_color'],
	[BADGE_STYLES.HIGHLIGHTED]: [
		'name',
		'style',
		'settings.status_label',
		'settings.text_bg_color',
		'settings.text_color',
		'settings.rounded',
		'settings.display_timestamp',
		'settings.timestamp_color',
	],
	[BADGE_STYLES.TILE]: [
		'name',
		'style',
		'logo',
		'settings.tile_format',
		'settings.text',
		'settings.display_timestamp',
	],
};

const BADGE_FORM_VALIDATIONS = [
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
		propertyName: 'settings.text_color',
		validations: [{ type: STATUS_PAGE_VALIDATIONS_HASH.COLOR }],
	},
	{
		propertyName: 'settings.status_label',
		validations: [
			{
				type: STATUS_PAGE_VALIDATIONS_HASH.MAX_LENGTH,
				options: [15],
			},
		],
	},
	{
		propertyName: 'settings.text',
		validations: [
			{
				type: STATUS_PAGE_VALIDATIONS_HASH.MAX_LENGTH,
				options: [15],
			},
		],
	},
	{
		propertyName: 'settings.text_bg_color',
		validations: [{ type: STATUS_PAGE_VALIDATIONS_HASH.COLOR }],
	},
	{
		propertyName: 'settings.timestamp_color',
		validations: [{ type: STATUS_PAGE_VALIDATIONS_HASH.COLOR }],
	},
	{
		propertyName: 'logo',
		validations: [{ type: STATUS_PAGE_VALIDATIONS_HASH.ATTACHMENT }],
	},
];

const BADGE_STYLE_FIELDS_SCHEMA = {
	textColor: {
		label: 'fs.status_page.status_embeds.badge.text_color',
		placeholder: 'fs.common.placeholders.color_code',
		required: true,
	},
	backgroundColor: {
		label: 'fs.status_page.status_embeds.badge.background_color',
		placeholder: 'fs.common.placeholders.color_code',
		required: true,
	},
	timestampColor: {
		label: 'fs.status_page.status_embeds.badge.timestamp_color',
		placeholder: 'fs.common.placeholders.color_code',
		required: true,
	},
	roundedCorners: {
		label: 'fs.status_page.status_embeds.badge.rounded_corners',
	},
	displayTimestamp: {
		label: 'fs.status_page.status_embeds.badge.display_timestamp',
	},
	tileStyle: {
		label: 'fs.status_page.status_embeds.badge.tile_style.label',
		optionValuePath: 'id',
		optionLabelPath: 'value',
		options: [
			{
				id: TILE_STYLES.LOGO_WITH_TEXT,
				value:
					'fs.status_page.status_embeds.badge.tile_style.options.logo_with_text',
			},
			{
				id: TILE_STYLES.ONLY_LOGO,
				value:
					'fs.status_page.status_embeds.badge.tile_style.options.only_logo',
			},
		],
	},
	uploadLogo: {
		label: 'fs.status_page.status_embeds.badge.upload_logo',
		fieldOptions: {
			svgImage: svgJar.compute(['upload'], {
				width: 24,
				height: 24,
			}).string,
			isImageField: true,
			uploadButtonText: 'fs.components.import.upload-image',
			canRemove: true,
			canChange: true,
			loadingPropertyName: 'isLoading',
			imageUrlPropertyName: 'canonicalUrl',
			loaderComponentPath: 'app-components/loading-spinner',
		},
		accept: '.jpg,.jpeg,.png',
		fieldClasses: 'status-page-file-field',
	},
};

const BADGE_FORM_SCHEMA = {
	name: 'status-embed-badge-form',
	formOptions: { class: 'ember-form' },
	fields: [
		{
			name: 'name',
			label: 'fs.status_page.status_embeds.badge.name.label',
			placeholder: 'fs.status_page.status_embeds.badge.name.placeholder',
			inputType: 'text-field',
			editable: true,
			required: true,
			autocomplete: 'off',
		},
		{
			name: 'style',
			label: 'fs.status_page.status_embeds.badge.style.label',
			optionValuePath: 'id',
			optionLabelPath: 'value',
			inputType: 'radio-field',
			editable: true,
			getChoices: [
				{
					id: BADGE_STYLES.COMPACT,
					value: 'fs.status_page.status_embeds.badge.style.options.compact',
				},
				{
					id: BADGE_STYLES.HIGHLIGHTED,
					value: 'fs.status_page.status_embeds.badge.style.options.highlighted',
				},
				{
					id: BADGE_STYLES.TILE,
					value: 'fs.status_page.status_embeds.badge.style.options.tile',
				},
			],
			fieldClasses: 'radio-group-fields-with-background embed-style-col3',
		},
		{
			name: 'style-options',
			inputType: 'render-component',
			label: 'fs.status_page.status_embeds.badge.style.label',
			fieldOptions: {
				componentPath: 'admin/status-page/embeds/badges/form/style-options',
				config: BADGE_STYLE_FIELDS_SCHEMA,
			},
			fields: [],
		},
	],
};

const BADGE_SETTINGS_DEFAULT_VALUES = {
	[BADGE_STYLES.COMPACT]: {
		text_color: BADGE_DEFAULT_COLORS.TEXT_COLOR,
	},
	[BADGE_STYLES.HIGHLIGHTED]: {
		text_bg_color: '#1c1c1c',
		text_color: '#ffffff',
		rounded: true,
		display_timestamp: true,
		timestamp_color: '#8e9eaa'
	},
	[BADGE_STYLES.TILE]: {
		tile_format: TILE_STYLES.LOGO_WITH_TEXT,
		display_timestamp: true,
		text: ''
	}
}

export {
	BADGE_FORM_SCHEMA,
	BADGE_STYLES,
	BADGE_DEFAULT_ROUNDED_VALUE,
	BADGE_DEFAULT_COLORS,
	BADGE_STYLE_FIELDS_SCHEMA,
	TILE_STYLES,
	BADGE_FORM_VALIDATIONS,
	BADGE_STYLE_FIELDS_MAP,
	BADGE_SETTINGS_DEFAULT_VALUES
};

const getAccordionConfig = (name, label, subTitle, fieldOptions = {}) => ({
	name,
	inputType: 'render-component',
	label,
	subTitle,
	fieldOptions: {
		componentPath: 'ui-components/accordion-in-form',
		subTitle,
		...fieldOptions
	},
});

const DISPLAY = {
	...getAccordionConfig(
		'display',
		'fs.status_page.customization.advanced.display.title',
		'fs.status_page.customization.advanced.display.description',
		{ expandOnInit: true }
	),
	fields: [
		{
			name: 'top_status_message',
			label: 'fs.status_page.customization.advanced.display.operational_message',
			placeholder: 'fs.status_page.customization.advanced.display.operational_message_placeholder',
			inputType: 'text-field',
			editable: true,
			required: true,
			disableCamelize: true,
			autocomplete: 'off',
			fieldClasses: 'advanced-field-single',
			fieldClass: 'settings'
		}
	],
};

const SEO = {
	...getAccordionConfig(
		'seo',
		'fs.status_page.customization.advanced.seo.title',
		'fs.status_page.customization.advanced.seo.description'
	),
	fields: [
		{
			name: 'allowSearchEngines',
			inputType: 'render-component',
			label: 'fs.status_page.customization.advanced.seo.allow_search_engines',
			subTitle: 'fs.status_page.customization.advanced.seo.show_in_search',
			fieldOptions: {
				componentPath: 'admin/status-page/customization/seo'
			},
			fields: [
				{
					name: 'title',
					label: 'fs.status_page.customization.advanced.seo.meta_title',
					placeholder: 'fs.status_page.customization.advanced.seo.meta_title_placeholder',
					inputType: 'text-field',
					editable: true,
					required: false,
					autocomplete: 'off',
					fieldClass: 'settings.seo_meta',
					hintPosition: 'bottom',
					hint: 'fs.status_page.customization.advanced.seo.recommended_characters',
					fieldOptions: {
						hintPosition: 'bottom'
					}
				},
				{
					name: 'keywords',
					label: 'fs.status_page.customization.advanced.seo.meta_keywords',
					placeholder: 'fs.status_page.customization.advanced.seo.meta_keywords_placeholder',
					inputType: 'text-field',
					editable: true,
					required: false,
					autocomplete: 'off',
					fieldClass: 'settings.seo_meta',
					hint: 'fs.status_page.customization.advanced.seo.recommended_keywords',
					fieldOptions: {
						hintPosition: 'bottom'
					}
				},
				{
					name: 'description',
					label: 'fs.status_page.customization.advanced.seo.meta_description',
					placeholder: 'fs.status_page.customization.advanced.seo.meta_description_placeholder',
					inputType: 'textarea-field',
					editable: true,
					required: false,
					autocomplete: 'off',
					fieldClass: 'settings.seo_meta',
					hint: 'fs.status_page.customization.advanced.seo.recommended_description_length',
					fieldOptions: {
						hintPosition: 'bottom'
					}
				}
			]
		}
	],
};

const GOOGLE_ANALYTICS = {
	...getAccordionConfig(
		'googleAnalytics',
		'fs.status_page.customization.advanced.google_analytics.title',
		'fs.status_page.customization.advanced.google_analytics.description'
	),
	fields: [
		{
			name: 'google_analytics_tracking_id',
			label: 'fs.status_page.customization.advanced.google_analytics.tracking_id',
			placeholder: 'fs.status_page.customization.advanced.google_analytics.tracking_id_placeholder',
			inputType: 'text-field',
			editable: true,
			required: false,
			disableCamelize: true,
			autocomplete: 'off',
			fieldClasses: 'advanced-field-single',
			fieldClass: 'settings'
		}
	],
};

const ADVANCED_FORM_SCHEMA = {
	name: 'status-page-advanced-form',
	formOptions: { class: 'ember-form' },
	showErrorMessage: true,
	fields: [DISPLAY, SEO, GOOGLE_ANALYTICS]
};

export { ADVANCED_FORM_SCHEMA };

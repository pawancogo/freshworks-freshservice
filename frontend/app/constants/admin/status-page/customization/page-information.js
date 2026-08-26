import svgJar from 'freshservice/helpers/svg-jar';

const BASIC = {
	name: 'basic',
	inputType: 'render-component',
	label: 'fs.status_page.customization.basic.title',
	subTitle: 'fs.status_page.customization.basic.sub_title',
	fieldOptions: {
		componentPath: 'ui-components/accordion-in-form',
		subTitle: 'fs.status_page.customization.basic.sub_title',
		expandOnInit: true,
		validationFields: [
			'name',
			'settings.description',
			'logo',
			'favicon',
			'customDomain'
		]
	},
	fields: [
		{
			name: 'name',
			label: 'fs.status_page.customization.name.label',
			placeholder: 'fs.status_page.customization.name.placeholder',
			inputType: 'text-field',
			editable: true,
			required: true,
			autocomplete: 'off',
		},
		{
			name: 'addDescription',
			inputType: 'render-component',
			fieldOptions: {
				componentPath: 'ui-components/toggle-reveal-field',
				label: 'fs.status_page.customization.add_description.text',
				propertyPath: 'settings.description',
			},
			fields: [
				{
					name: 'description',
					label: 'fs.status_page.customization.add_description.label',
					placeholder:
						'fs.status_page.customization.add_description.placeholder',
					inputType: 'textarea-field',
					editable: true,
					autocomplete: 'off',
					fieldClass: 'settings',
				},
			],
		},
		{
			name: 'titleAndIcons',
			inputType: 'render-component',
			label: '',
			fieldOptions: {
				componentPath: 'admin/status-page/customization/title-and-icons'
			},
			fields: [
				{
					name: 'logo',
					inputType: 'file-field',
					label: 'fs.status_page.customization.company_logo',
					editable: true,
					autocomplete: 'off',
					fieldOptions: {
						svgImage: svgJar.compute(['upload'], {
							width: 24,
							height: 24,
						}).string,
						isImageField: true,
						uploadButtonText: 'Upload Image',
						canRemove: true,
						canChange: true,
						loadingPropertyName: 'isLoading',
						imageUrlPropertyName: 'canonicalUrl',
						loaderComponentPath: 'app-components/loading-spinner',
					},
					accept: '.jpg,.jpeg,.png',
					fieldClasses: 'status-page-file-field',
				},
				{
					name: 'favicon',
					inputType: 'file-field',
					label: 'fs.status_page.customization.favicon',
					editable: true,
					autocomplete: 'off',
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
				}
			]
		},
		{
			name: 'statusPageDomainSettings',
			inputType: 'render-component',
			fieldOptions: {
				componentPath: 'admin/status-page/customization/custom-domain'
			},
			fields: [
				{
					name: 'isCustomDomain',
					label: 'fs.status_page.customization.status_page_url.label',
					optionValuePath : 'id',
					optionLabelPath : 'value',
					inputType: 'radio-field',
					editable: true,
					getChoices: [
						{ id: false, value: 'fs.status_page.customization.status_page_url.default.label' },
						{ id: true, value: 'fs.status_page.customization.status_page_url.custom.label' }]
				}
			],
		}
	],
};

const SUPPORT = {
	name: 'support',
	inputType: 'render-component',
	label: 'fs.status_page.customization.support.title',
	subTitle: 'fs.status_page.customization.support.sub_title',
	fieldOptions: {
		componentPath: 'ui-components/accordion-in-form',
		subTitle: 'fs.status_page.customization.support.sub_title',
		validationFields: [
			'settings.support.portal_url',
			'settings.support.report_problem_url',
			'settings.support.phone_number'
		]
	},
	fields: [{
		name: 'portal_url',
		label: 'fs.status_page.customization.support.set_support_url',
		placeholder: 'fs.status_page.customization.support.url_placeholder',
		inputType: 'text-prefix-suffix-field',
		editable: true,
		fieldOptions: {
			prefixValue: 'https://'
		},
		disableCamelize: true,
		fieldClasses: 'status-page-url',
		fieldClass: 'settings.support',
	},{
		name: 'phone_number',
		inputType: 'render-component',
		fieldOptions: {
			componentPath: 'admin/status-page/customization/support-phone-number',
		},
		disableCamelize: true,
		fieldClass: 'settings.support'
	},{
		name: 'report_problem_url',
		label: 'fs.status_page.customization.support.set_report_problem_url',
		placeholder: 'fs.status_page.customization.support.url_placeholder',
		inputType: 'text-prefix-suffix-field',
		editable: true,
		fieldOptions: {
			prefixValue: 'https://',
		},
		disableCamelize: true,
		fieldClasses: 'status-page-url',
		fieldClass: 'settings.support',
	}]
}

const HEADER_AND_FOOTER = {
	name: 'headerAndFooter',
	inputType: 'render-component',
	label: 'fs.status_page.customization.header_and_footer.title',
	fieldOptions: {
		componentPath: 'ui-components/accordion-in-form',
		subTitle: 'fs.status_page.customization.header_and_footer.sub_title',
		validationFields: [
			'settings.headers',
			'settings.footers',
			'settings.copyright_disclaimer',
			'settings.home_page_url',
			'settings.social_links'
		]
	},
	fields: [
		{
			name: 'headers',
			inputType: 'render-component',
			label: '',
			fieldOptions: {
				isField: true,
				componentPath: 'admin/status-page/customization/header-links',
				textInputLabel: 'fs.status_page.customization.header_and_footer.header_text',
				textInputPlaceholder: 'fs.common.placeholder.enter_text_here'
			},
			fields:[],
			fieldClass: 'settings'
		},
		{
			name: 'footers',
			inputType: 'render-component',
			label: '',
			fieldOptions: {
				componentPath: 'app-components/add-links',
				addLinkLabel: 'fs.status_page.customization.header_and_footer.add_footer_link',
				textInputLabel: 'fs.status_page.customization.header_and_footer.footer_text',
				textInputPlaceholder: 'fs.common.placeholder.enter_text_here',
				disableAddTooltip: 'fs.status_page.customization.header_and_footer.add_tooltip',
				maxLinks: 7,
				isField: true,
				isLinkInputRequired: true,
				isTextInputRequired: true,
			},
			fields:[],
			fieldClass: 'settings',
		},
		{
			name: 'copyright_disclaimer',
			label: 'fs.status_page.customization.header_and_footer.copyright_disclaimer',
			placeholder: 'fs.common.placeholder.enter_text_here',
			inputType: 'text-field',
			editable: true,
			autocomplete: 'off',
			disableCamelize: true,
			fieldClass: 'settings',
		},
		{
			name: 'show_rss',
			inputType: 'render-component',
			label: 'fs.status_page.customization.header_and_footer.rss.label',
			fieldOptions: {
				componentPath: 'ui-components/switch-with-description',
				description: 'fs.status_page.customization.header_and_footer.rss.description',
			},
			fieldClass: 'settings',
			disableCamelize: true,
			fields:[]
		},
		{
		name: 'home_page_url',
		label: 'fs.status_page.customization.header_and_footer.home_page_url',
		placeholder: 'fs.common.url_placeholder',
		inputType: 'text-prefix-suffix-field',
		editable: true,
		fieldOptions: {
			prefixValue: 'https://'
		},
		disableCamelize: true,
		fieldClasses: 'status-page-url',
		fieldClass: 'settings',
	},
	{
		name: 'social_links',
		inputType: 'render-component',
		label: '',
		fieldOptions: {
			componentPath: 'app-components/add-links',
			addLinkLabel: 'fs.status_page.customization.header_and_footer.add_social_link',
			textInputLabel: 'fs.status_page.customization.header_and_footer.social_platform',
			textInputPlaceholder: 'fs.common.placeholder.enter_text_here',
			disableAddTooltip: 'fs.status_page.customization.header_and_footer.add_tooltip',
			isLinkInputRequired: true,
			isTextInputRequired: true,
		},
		fields:[],
		disableCamelize: true,
		fieldClass: 'settings',
	},
]
};

const PAGE_INFORMATION_FORM_SCHEMA = {
	name: 'status-page-page-information-form',
	formOptions: { class: 'ember-form' },
	showErrorMessage: true,
	fields: [BASIC, SUPPORT, HEADER_AND_FOOTER]
};

const ATTACHMENT_RECOMMENDED_SIZES = {
	favicon: 16,
	logo: 60
};

const MAX_FOOTER_LINKS = 7;

const SOCIAL_LINKS = [
	{ label: 'X (formerly Twitter)', value: 'x', icon: 'twitter-x-outline' },
	{ label: 'LinkedIn', value: 'linkedin', icon: 'linkedin-outline' },
	{ label: 'Instagram', value: 'instagram', icon: 'instagram-outline' },
	{ label: 'YouTube', value: 'youtube', icon: 'youtube-outline' },
	{ label: 'Facebook', value: 'facebook', icon: 'facebook-outline' },
	{ label: 'GitHub', value: 'github', icon: 'github-outline' },
	{ label: 'RSS', value: 'rss', icon: 'rss' },
	{ label: 'Home', value: 'home', icon: 'home-outline' }
];

const CUSTOM_DOMAIN_STATUS = {
	VERIFIED: 'VERIFIED',
	PENDING: 'PENDING',
	CONFIGURATION_ERROR: 'CONFIGURATION_ERROR',
	NOT_SET: 'NOT_SET'
}

export {
	PAGE_INFORMATION_FORM_SCHEMA,
	ATTACHMENT_RECOMMENDED_SIZES,
	MAX_FOOTER_LINKS,
	SOCIAL_LINKS,
	CUSTOM_DOMAIN_STATUS
};

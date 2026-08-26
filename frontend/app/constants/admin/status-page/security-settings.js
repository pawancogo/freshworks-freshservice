const SECURITY_SETTINGS_SCHEMA = {
	name: 'status-page-security-settings-form',
	formOptions: { class: 'ember-form' },
	fields: [
		{
			name: 'security-settings-render-component',
			inputType: 'render-component',
			fieldOptions: {
				componentPath: 'admin/status-page/security-settings/render-component',
			},
			fields: [
			],
		}
	],
};

const STATUS_PAGE_TYPE_CONFIRMATION_DETAILS = {
	TO_PUBLIC: {
		title: 'fs.status_page.security_settings.status_page_type.convert.public.title',
		description: 'fs.status_page.security_settings.status_page_type.convert.public.description'
	},
	TO_PRIVATE: {
		title: 'fs.status_page.security_settings.status_page_type.convert.private.title',
		description: 'fs.status_page.security_settings.status_page_type.convert.private.description'
	}
};

const RESTRICT_CONFIRMATION_DETAILS = {
	enable: {
		title: 'fs.status_page.security_settings.email_domains.access_restriction.confirm_dialog.enable.title',
		description: 'fs.status_page.security_settings.email_domains.access_restriction.confirm_dialog.enable.description'
	},
	disable: {
		title: 'fs.status_page.security_settings.email_domains.access_restriction.confirm_dialog.disable.title',
		description: 'fs.status_page.security_settings.email_domains.access_restriction.confirm_dialog.disable.description'
	}
};

const SIDE_BAR = [
	{
		title: 'fs.status_page.security_settings.status_page_types',
		description: [
			{
				text: 'fs.status_page.security_settings.side_bar.status_page_type_public'
			},
			{
				text: 'fs.status_page.security_settings.side_bar.status_page_type_private'
			}
		],
		link: {
			name: 'fs.common.learn_more',
			url: 'https://support.freshservice.com/en/support/solutions/articles/50000009912-fine-tuning-the-security-settings-of-the-status-page#:~:text=The%20types%20of%20status%20pages%20based%20on%20privacy%20levels'
		}
	},
	{
		title: 'fs.login_policy.header',
		description: [
			{
				text: 'fs.status_page.security_settings.side_bar.login_policy'
			}
		],
		link: {
			name: 'fs.common.learn_more',
			url: 'https://support.freshservice.com/en/support/solutions/articles/50000009912-fine-tuning-the-security-settings-of-the-status-page#:~:text=Step%202%3A%20Select%20the%20login%20policy%20for%20the%20private%20Status%20Page'
		}
	},
	{
		title: 'fs.status_page.security_settings.restricting_access_ip_address',
		description: [
			{
				text: 'fs.status_page.security_settings.side_bar.restricting_access_ip_address'
			}
		],
		link: {
			name: 'fs.common.learn_more',
			url: 'https://support.freshservice.com/en/support/solutions/articles/50000009912-fine-tuning-the-security-settings-of-the-status-page#:~:text=Step%203%3A%20Set%20up%20IP%20address%20restrictions%20for%20private%20and%20public%20status%20pages%20(optional)'
		}
	},
];

const PAGE_TYPE_OPTIONS = [
	{
		id: false,
		label: 'fs.status_page.security_settings.status_page_type.public',
		description: 'fs.status_page.security_settings.status_page_type.public_description',
	},
	{
		id: true,
		label: 'fs.status_page.security_settings.status_page_type.private',
		description: 'fs.status_page.security_settings.status_page_type.private_description',
	}
];

const PAGE_TYPE_LABEL_COMPONENT_PATH = {
	labelComponentPath: 'admin/status-page/security-settings/status-page-type-option-label'
};

const MAX_EMAIL_DOMAINS = 20;
const MIN_EMAIL_DOMAINS = 1;

const EMAIL_DOMAIN_ERRORS = {
	MIN_LIMIT: 'fs.validation.custom_array_length_validation.min_total_length',
	INVALID_FORMAT: 'fs.validation.invalid_domain_format',
	MAX_LIMIT: 'fs.validation.custom_array_length_validation.max_total_length'
};

const IP_LIMIT = 50;

const DISABLED_ADD_TOOLTIP = "fs.status_page.security_settings.ip_restrictions.disabled_add";

export {
	SECURITY_SETTINGS_SCHEMA,
	STATUS_PAGE_TYPE_CONFIRMATION_DETAILS,
	RESTRICT_CONFIRMATION_DETAILS,
	SIDE_BAR,
	PAGE_TYPE_OPTIONS,
	PAGE_TYPE_LABEL_COMPONENT_PATH,
	MAX_EMAIL_DOMAINS,
	MIN_EMAIL_DOMAINS,
	EMAIL_DOMAIN_ERRORS,
	IP_LIMIT,
	DISABLED_ADD_TOOLTIP
};

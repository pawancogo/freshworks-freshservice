const EMAIL_FORM_SCHEMA = {
	name: 'status-page-email-form',
	formOptions: { class: 'ember-form' },
	fields: [
		{
			name: 'emailConfigId', // sendFrom email id
			label: 'fs.status_page.customization.email.send_email.label',
			placeholder: 'fs.status_page.customization.email.send_email.placeholder',
			inputType: 'power-select-field',
			editable: true,
			optionValuePath: 'id',
			optionLabelPath: 'replyEmail',
			renderInPlace: true,
			searchEnabled: true,
			fieldOptions: {
				hintPosition: 'bottom',
			},
		},
		{
			name: 'replyToEmailAddress',
			inputType: 'render-component',
			fieldOptions: {
				componentPath: 'admin/status-page/customization/email/reply-to'
			},
			fields: [],
			fieldClasses: 'reply-to-email',
		},
		{
			name: 'show_email_unsubscribe',
			inputType: 'render-component',
			label: 'fs.status_page.customization.email.add_unsubscribe_link.title',
			fieldOptions: {
				componentPath: 'ui-components/switch-with-description',
				description: 'fs.status_page.customization.email.add_unsubscribe_link.description'
			},
			fields: [],
			disableCamelize: true,
			fieldClass: 'settings'
		}
	]
};

const EMAIL_CONFIGS_QUERY_HASH = '[{"value":true, "condition":"active", "operator":"is"}]';

const DRAFT_EMAIL_STATES = {
	EDITABLE: 1,
	VERIFIED: 2,
	VERIFICATION_PENDING: 3
}

export { EMAIL_FORM_SCHEMA, EMAIL_CONFIGS_QUERY_HASH, DRAFT_EMAIL_STATES };

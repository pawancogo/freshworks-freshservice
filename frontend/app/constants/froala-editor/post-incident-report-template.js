import { FROALA_TOOLBAR_OPTIONS_ALL } from 'freshservice/constants/froala-editor/all';
import { FROALA_TOOLBAR_OPTIONS_PLACEHOLDERS } from 'freshservice/constants/froala-editor/default';

const PIR_TEMPLATE_FROALA_ID = 'pir-template-froala-editor';

const PIR_TEMPLATE_FORM_FIELDS = [
	{
		inputType: 'textarea-field',
		name: 'contentHtml',
		label: 'fs.post_incident_report.templates.form.content_html',
		autocomplete: 'off',
		editable: true,
		required: false,
		fieldOptions: {
			...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
			...FROALA_TOOLBAR_OPTIONS_PLACEHOLDERS.fieldOptions,
			height: 1024,
			placeholderText:
				'fs.post_incident_report.templates.form.content_html_placeholder',
			id: PIR_TEMPLATE_FROALA_ID,
			renderInPlace: true,
			richText: true,
			useDivOnEnter: true,
			toolbarContainer: '#custom-toolbar',
			toolbarButtons: [
				'paragraphFormat',
				'fontFamily',
				'fontSize',
				'textColor',
				'backgroundColor',
				'color',
				'bold',
				'strikeThrough',
				'italic',
				'underline',
				'align',
				'formatOL',
				'formatUL',
				'outdent',
				'indent',
				'insertLink',
				'insertTable',
				'insertImage',
				'insertHR',
				'clearFormatting',
				'codeInsert',
				'html',
			],
			colorsText: [
				...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions.colorsText,
				'#475867',
			],
			colorsBackground: [
				...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions.colorsBackground,
				'#ebeff3',
			],
			forcedLightTheme: true,
		},
	},
];

const PLACEHOLDER_MODULES = [
	'ticket',
	'ticket_fields',
	'helpdesk',
	'alert',
	'requester',
];

const EDIT_TEMPLATE_TITLE_FIELDS = [
	{
		inputType: 'text-field',
		name: 'title',
		label: 'fs.post_incident_report.templates.form.title',
		autocomplete: 'off',
		editable: true,
		required: true,
		maxlength: 255,
	},
];

const PIR_UPLOAD_TEMPLATE_ERROR_MESSAGE = {
	bad_request:
		'fs.post_incident_report.templates.create_modal.template_upload_failed',
};

export {
	PIR_TEMPLATE_FORM_FIELDS,
    EDIT_TEMPLATE_TITLE_FIELDS,
	PIR_UPLOAD_TEMPLATE_ERROR_MESSAGE,
	PLACEHOLDER_MODULES
};

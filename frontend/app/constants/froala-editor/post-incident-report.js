import { FROALA_TOOLBAR_OPTIONS_ALL } from 'freshservice/constants/froala-editor/all';
import { FROALA_TOOLBAR_OPTIONS_PLACEHOLDERS } from 'freshservice/constants/froala-editor/default';

const POST_INCIDENT_REPORT_FROALA_ID = 'pir-froala-editor';

const POST_INCIDENT_REPORT_FORM_FIELDS = [
	{
		inputType: 'text-field',
		name: 'subject',
		label: 'fs.tickets.post_incident_report.subject',
		autocomplete: 'off',
		editable: true,
		maxlength: 255,
		placeholder: 'fs.tickets.post_incident_report.title_placeholer',
		required: true,
		fieldClasses: 'subject-text-field'
	},
	{
		inputType: 'textarea-field',
		name: 'contentHtml',
		label: 'fs.tickets.post_incident_report.content_html',
		autocomplete: 'off',
		editable: true,
		required: false,
		fieldOptions: {
			...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
			...FROALA_TOOLBAR_OPTIONS_PLACEHOLDERS.fieldOptions,
			id: POST_INCIDENT_REPORT_FROALA_ID,
			renderInPlace: true,
			richText: true,
			height: 1056,
			useDivOnEnter: true,
			toolbarContainer: '#custom-toolbar',
			toolbarButtons: [
				'paragraphFormat', 'fontFamily', 'fontSize', 'textColor',
				'backgroundColor', 'color', 'bold', 'strikeThrough',
				'italic', 'underline', 'align', 'formatOL', 'formatUL',
				'outdent', 'indent', 'insertLink', 'insertTable',
				'insertImage', 'insertHR',
				'clearFormatting', 'codeInsert', 'html'
			],
			placeholderModules: [
				'ticket',
				'ticket_fields',
				'helpdesk',
				'alert',
				'requester',
			],
			colorsText: [...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions.colorsText, '#475867'],
			colorsBackground: [...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions.colorsBackground, '#ebeff3'],
			forcedLightTheme: true
		},
	},
];
const FEEDBACK_OPTIONS = [
	{
		id: 1,
		value: 'fs.tickets.post_incident_report.freddy.feedback.options.includes_inaccurate_information'
	},
	{
		id: 2,
		value: 'fs.tickets.post_incident_report.freddy.feedback.options.too_brief'
	},
	{
		id: 3,
		value: 'fs.tickets.post_incident_report.freddy.feedback.options.too_descriptive_detailed'
	},
	{
		id: 4,
		value: 'fs.tickets.post_incident_report.freddy.feedback.options.too_repetitive'
	},
	{
		id: 5,
		value: 'fs.tickets.post_incident_report.freddy.feedback.options.poor_formatting'
	},
	{
		id: 6,
		value: 'fs.tickets.post_incident_report.freddy.feedback.options.others'
	}
]

const FEEDBACK_FIELDS = [
	{
		inputType: 'checkbox-group',
		name: 'feedbackOptionsList',
		optionValuePath: 'value',
		optionLabelPath: 'value',
		editable: true,
		disableCamelize: true,
		fieldClasses: 'feedback-checkbox-group',
		getChoices: FEEDBACK_OPTIONS
	}
];

const FEEDBACK_MAIL_TYPE = 'Major Incident Management';
export { POST_INCIDENT_REPORT_FORM_FIELDS, FEEDBACK_FIELDS, FEEDBACK_MAIL_TYPE };

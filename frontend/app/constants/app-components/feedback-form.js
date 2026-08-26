const FEEDBACK_FORM_DEFAULT_FIELDS = [
	{
		inputType: 'textarea-field',
		name: 'feedbackComments',
		indeterminate: true,
		label: 'fs.tickets.post_incident_report.freddy.feedback.textarea_label',
		placeholder:
			'fs.tickets.post_incident_report.freddy.feedback.textarea_placeholder',
		editable: true,
	},
];

const FEEDBACK_URL = '/feedback';

export { FEEDBACK_FORM_DEFAULT_FIELDS, FEEDBACK_URL };

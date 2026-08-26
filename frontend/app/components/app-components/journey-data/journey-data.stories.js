import { hbs } from 'ember-cli-htmlbars';

export default {
	component: 'AppComponentsJourneyData',
	parameters: {
		docs: {
			description: {
				component: 'This component displays the journey data associated with journey activites in a two column layout. Unlike other formserv field types, it renders paragraph and attachment field type data spanned across two columns.'
			}
		}
	}
}

export const Default = {
	render: (args) => {
		return {
			template: hbs`
				<AppComponents::JourneyData @journeyData={{this.journeyData}} />
        `,
			context: {
				...args
			},
		};
	},

	name: 'Default',

	argTypes: {
		journeyData: {
			description: 'An array of fields data. Each field data should be an object with field_name, field_label, field_value and field_type.',
			type: {
				name: 'array'
			}
		}
	},

	args: {
		journeyData: [
			{
				"field_name": "cf_initiator_form_text",
				"field_label": "Text field",
				"field_value": "Andrea onb't ~!@#$%^&*()_+{}|:\"&lt;&gt;?,./;'[]\\-=",
				"field_type": 1001
			},
			{
				"field_name": "cf_initiator_form_empty_text",
				"field_label": "Empty Text field",
				"field_value": null,
				"field_type": 1001
			},
			{
				"field_name": "cf_text_field",
				"field_label": "Text field",
				"field_value": "text",
				"field_type": 1001
			},
			{
				"field_name": "cf_paragraph_field",
				"field_label": "Paragraph field",
				"field_value": "John Doe is an experienced engineer specializing in AI. With 10 years in the industry, He are skilled in solving complex problems and driving innovation. Engineering holds a degree in Computer science from Stanford univ.",
				"field_type": 1008
			},
			{
				"field_name": "cf_checkbox_field",
				"field_label": "Checkbox field",
				"field_value": true,
				"field_type": 1006
			},
			{
				"field_name": "cf_number_field",
				"field_label": "Number field",
				"field_value": "868758476",
				"field_type": 1021
			},
			{
				"field_name": "cf_dropdwon_field",
				"field_label": "Dropdwon field",
				"field_value": "First Choice",
				"field_type": 1003
			},
			{
				"field_name": "cf_level11",
				"field_label": "Dependent Level1",
				"field_value": "category 1",
				"field_type": 1003
			},
			{
				"field_name": "cf_level12",
				"field_label": "Dependent Level2",
				"field_value": "subcategory 2",
				"field_type": 1003
			},
			{
				"field_name": "cf_level13",
				"field_label": "Dependent Level3",
				"field_value": "item 2",
				"field_type": 1003
			},
			{
				"field_name": "msf_multi_dropdown_field",
				"field_label": "Multi dropdown field",
				"field_value": ["First Choice", "Second Choice", "Third Choice !@#$%^&*()`-=_+[]{}|\\;':\"<>?,./"],
				"field_type": 1019
			},
			{
				"field_name": "cf_date_field",
				"field_label": "Date field",
				"field_value": "02-26-2025  7:45 PM",
				"field_type": 1007,
				"date_only": false
			},
			{
				"field_name": "cf_decimal_field",
				"field_label": "Decimal field",
				"field_value": "35.84",
				"field_type": 1010
			},
			{
				"field_name": "cf_url_field",
				"field_label": "URL field",
				"field_value": '<a href="https://fsl2warriors.freshservice.com/support/employee_offboarding/new" target="_blank" rel="noreferrer">https://fsl2warriors.freshservice.com/support/employee_offboarding/new</a>',
				"field_type": 1009
			},
			{
				"field_name": "cf_attachment_field",
				"field_label": "Attachment field",
				"field_value": [
					{
						"attachable_type": "JourneyData",
						"attachment_url": "https://blacksquad.ind-attachments.freshservice.com/84302000092/original/Screenshot%202024-12-18%20at%204.52.59%E2%80%AFPM.png",
						"canonical_path": "/itil/attachments/29000020348",
						"canonical_url": "https://blacksquad.freshservice.com/itil/attachments/29000020348",
						"content_type": "image/png",
						"created_at": "2025-02-18T08:23:05-06:00",
						"has_access": true,
						"id": 29000020348,
						"name": "PreviousEmploymentDetails.png",
						"parent_id": 29000122139,
						"size": 1278603,
						"updated_at": "2025-02-18T08:23:45-06:00"
					},
					{
						"attachable_type": "JourneyData",
						"attachment_url": "https://blacksquad.ind-attachments.freshservice.com/94302000092/original/Screenshot%202024-12-09%20at%205.00.43%E2%80%AFPM.png",
						"canonical_path": "/itil/attachments/29000020349",
						"canonical_url": "https://blacksquad.freshservice.com/itil/attachments/29000020349",
						"content_type": "image/png",
						"created_at": "2025-02-18T08:23:06-06:00",
						"has_access": true,
						"id": 29000020349,
						"name": "newHireDetails.png",
						"parent_id": 29000122139,
						"size": 235202,
						"updated_at": "2025-02-18T08:23:45-06:00"
					}
				],
				"field_type": 1014
			},
			{
				"field_name": "cf_mandatory_checkbox",
				"field_label": "nested checkbox ds",
				"field_value": true,
				"field_type": 1006
			},
			{
				"field_name": "cf_empty_attachment_field",
				"field_label": "Empty attachment field",
				"field_value": null,
				"field_type": 1014
			},
			{
				"field_name": "cf_nested_text",
				"field_label": "nested text ds",
				"field_value": "nested text DS",
				"field_type": 1001
			},
			{
				"field_name": "cf_email",
				"field_label": "Email field",
				"field_value": "support123@team.com",
				"field_type": 1001
			}
		]
	}
};


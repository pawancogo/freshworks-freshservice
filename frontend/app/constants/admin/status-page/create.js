const CREATE_FORM_SCHEMA = {
	name: 'status-page-form',
	formOptions: { class: 'ember-form' },
	fields: [
		{
			name: 'name',
			label: 'fs.status_page.create.name.label',
			placeholder: 'fs.status_page.create.name.placeholder',
			inputType: 'text-field',
			editable: true,
			required: true,
			autocomplete: 'off',
		},
		{
			name: 'domain',
			label: 'fs.status_page.create.domain.label',
			placeholder: 'fs.status_page.create.domain.placeholder',
			inputType: 'text-prefix-suffix-field',
			editable: true,
			required: true,
			maxlength: 255,
			fieldClasses: 'status-page-domain',
		},
		{
			name: 'status-page-type',
			inputType: 'render-component',
			fieldClasses: 'status-page-type-container',
			fieldOptions: {
				componentPath: 'ui-components/radio-field-with-description',
				choices: [
					{
						value: false,
						label: 'fs.status_page.create.status_page_type.public',
						description:
							'fs.status_page.create.status_page_type.public_description',
					},
					{
						value: true,
						label: 'fs.status_page.create.status_page_type.private',
						description:
							'fs.status_page.create.status_page_type.private_description',
					},
				],
				propertyName: 'private',
				label: 'fs.status_page.create.status_page_type.label',
				labelComponentPath: 'admin/status-page/customization/custom-label',
				customClasses: 'status-page-type',
			},
			fields: [],
		},
	],
};

export { CREATE_FORM_SCHEMA };

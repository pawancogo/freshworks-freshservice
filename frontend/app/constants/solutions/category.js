const NEW_CATEGORY_FORM_SCHEMA = {
	formOptions: {
		class: 'ember-form'
	},
	fields: [{
		name: 'name',
		label: 'fs.common.name',
		inputType: 'text-field',
		editable: true,
		required: true,
		placeholder: 'fs.solutions.category.form.name_placeholder',
		autocomplete: 'off'
	}, {
		name: 'description',
		label: 'fs.common.description',
		placeholder: 'fs.common.placeholders.description',
		inputType: 'textarea-field',
		editable: true
	}]
};

export {
	NEW_CATEGORY_FORM_SCHEMA
};

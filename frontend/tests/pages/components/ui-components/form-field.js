import { collection, attribute, property } from "ember-cli-page-object";

const inputField = {
	label: {
		scope: '.form-field--label'
	},
	input: {
		scope: '.form-field--control',
		placeholder: attribute('placeholder'),
		required: property('required'),
		checked: property('checked'),
		//only available if field is text-prefix-suffix-field
		prefix: {
			scope: '.prefix-container'
		},
		//only available if field is text-prefix-suffix-field
		suffix: {
			scope: '.suffix-container'
		},
		//only available if field is text-prefix-suffix-field
		field: {
			scope: 'input'
		}
	},
	hint: {
		scope: '.form-hint-custom'
	},
	error: {
		scope: '.form-field--errors'
	}
}

const fileField = {
	scope: '.file-field',
	label: {
		scope: '.form-field--label'
	},
	image: {
		scope: '.image-preview',
		url: attribute('src')
	},
	fileSection: {
		scope: '.file-section',
		hint: {
			scope: '.description'
		}
	},
	removeFile: {
		scope: '.image-controls-section .remove'
	},
	error: {
		scope: '.form-field--errors'
	}
}

const radioGroup = {
	label: {
		scope: 'legend .form-field--label'
	},
	radioFields: collection('.radio-field.form-field', inputField)
}

const colorInputField = {
	textInput: {
		...inputField
	},
	colorInput: {
		scope: '[data-test-id="color-input-wrapper"] input'
	}
}

const toggleSwitchField = {
	label: {
		scope: 'legend .form-field--label'
	},
	checkbox: {
		scope: 'input',
		checked: property('checked')
	}
}

const getColorInputFieldPageObject = (propertyName) => {
	return {
		scope: `[data-test-id="${propertyName}"]`,
		textInput: {
			scope: `[data-test-field-name="${propertyName}"]`,
			...inputField
		},
		colorInput: {
			scope: '[data-test-id="color-input-wrapper"] input'
		}
	}
};

export default inputField;
export {
	fileField,
	radioGroup,
	colorInputField,
	toggleSwitchField,
	getColorInputFieldPageObject
}

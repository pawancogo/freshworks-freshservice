import { FROALA_TOOLBAR_OPTIONS_ALL } from 'freshservice/constants/froala-editor/all';
import { handleElementFocus } from 'freshservice/utils/form-field-utils/common';

const EDITOR_SELECTOR = '.textarea-field .froala-editor-container';
const EDITOR_PLACEHOLDER_SELECTOR = '.froala-editor-container';
// Default config with frequently used options
const FROALA_TOOLBAR_COMMON_FIELD_OPTIONS = {
	fieldOptions: {
		...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
		...{
			placeholderText: 'fs.form.froala.description_textarea_placeholder',
			toolbarButtons : [
				'bold', 'italic', 'underline', 'formatOL', 'formatUL',
				'outdent', 'indent', 'textColor', 'backgroundColor',
				'insertLink', 'insertImage', 'clearFormatting'
			],
		}
	}
}
const FROALA_TOOLBAR_OPTIONS_DEFAULT = {
	fieldOptions: {
		...FROALA_TOOLBAR_COMMON_FIELD_OPTIONS.fieldOptions,
		events: {
			blur: function () {
				document.querySelector(EDITOR_SELECTOR).classList.remove('focus');
			},
			focus: function () {
				document.querySelector(EDITOR_SELECTOR).classList.add('focus');
			}
		}
	}
};

// Config specific to froala editor which has placeholder component
const FROALA_TOOLBAR_OPTIONS_PLACEHOLDERS = {
	fieldOptions: {
		...FROALA_TOOLBAR_COMMON_FIELD_OPTIONS.fieldOptions,
		acceptPlaceholders:true,
		events: {
			focus: () => {
				const froalaEditor = document.querySelector(EDITOR_PLACEHOLDER_SELECTOR);
				const placeholderEligibleFields = document.querySelectorAll('.placeholder-target, [data-placeholder-target="true"]');
				handleElementFocus(placeholderEligibleFields);
				//<AppComponents::Placeholders/> component will know that placeholder content should go in this element
				froalaEditor.classList.add('current-placeholder-target');
				froalaEditor.classList.add('focus');
			},
			blur: () => {
				document.querySelector(EDITOR_PLACEHOLDER_SELECTOR).classList.remove('focus')
			}
		}
	}
};

export {
	FROALA_TOOLBAR_OPTIONS_DEFAULT,
	FROALA_TOOLBAR_OPTIONS_PLACEHOLDERS
}

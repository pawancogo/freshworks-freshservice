import { FROALA_TOOLBAR_OPTIONS_ALL } from 'freshservice/constants/froala-editor/all';

const EDITOR_SELECTOR = '.textarea-field .froala-editor-container';

// Default config with frequently used options + insert canned response button
const FROALA_TOOLBAR_OPTIONS_DEFAULT = {
	fieldOptions: {
		...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
		...{
			useDivOnEnter: true, // custom flag, used in froala-extended component
			skipEmptyBR: true,
			tabSpaces: false,
			placeholderText: 'fs.form.froala.description_textarea_placeholder',
			toolbarButtons: { 		// alternate syntax to `'toolbarButtons': []` but with left/right alignment
				leftButtons: {
					buttons: [
						'bold', 'italic', 'underline', 'formatOL', 'formatUL',
						'outdent', 'indent', 'textColor', 'backgroundColor',
						'insertLink', 'insertImage', 'clearFormatting'
					],
					align: 'left',
					buttonsVisible: 12 // above buttons count
				},
				rightButtons: {
					buttons: ['insertCannedResponse'],
					align: 'right'
				}
			},
			retainCursorPosition: true,
			events: {
				blur : function () {
					document.querySelector(EDITOR_SELECTOR).classList.remove('focus');
				},
				focus: function () {
					document.querySelector(EDITOR_SELECTOR).classList.add('focus');
				}
			}
		}
	}
};

export {
	FROALA_TOOLBAR_OPTIONS_DEFAULT
}

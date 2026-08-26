import { FROALA_TOOLBAR_OPTIONS_ALL } from 'freshservice/constants/froala-editor/all';

// Config specific to solution article form
const FROALA_TOOLBAR_OPTIONS_ATTACHMENT_FORM = {
	fieldOptions: {
		...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
		...{
			toolbarButtons : [
				'bold', 'italic', 'underline', 'formatOL', 'formatUL',
				'outdent', 'indent', 'textColor', 'backgroundColor',
				'insertLink', 'insertImage', 'clearFormatting'
			],
			tabSpaces: false
		}
	}
};

export {
	FROALA_TOOLBAR_OPTIONS_ATTACHMENT_FORM
}
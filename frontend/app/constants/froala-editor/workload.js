import { FROALA_TOOLBAR_OPTIONS_ALL } from "./all";
const FROALA_OPTIONS = {
	...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
	richText: true,
	renderInPlace: true,
	placeholderText: '',
	height: 120,
	id: 'wlm-edit-assignments-description',
	tabSpaces: false,
	autofocus: true,
	toolbarButtons: [
		'bold', 'strikeThrough', 'italic', 'underline', 'align',
		'formatOL', 'formatUL', 'outdent', 'indent', 'insertTable', 'insertLink'
	]
};

const FROALA_OPTIONS_PROJECT_MANAGEMENT = {
	...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
	richText: true,
	renderInPlace: true,
	placeholderText: '',
	id: 'wlm-edit-assignments-description',
	height: 120,
	tabSpaces: false,
	autofocus: true,
	toolbarButtons: [
		'bold', 'italic', 'underline',
		'formatOL', 'formatUL', 'insertLink', 'inlineClass', 'emoticons', 'clearFormatting',
	]
};

export {
	FROALA_OPTIONS,
	FROALA_OPTIONS_PROJECT_MANAGEMENT
}

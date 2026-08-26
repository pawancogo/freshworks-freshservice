import { FROALA_TOOLBAR_OPTIONS_ALL } from 'freshservice/constants/froala-editor/all';
const EDITOR_MODES_TO_NO_OF_BUTTONS = {
	'side-modal': 10,
	'full-page': 12,
	'accordion-side-modal': 6,
}

function getFroalaCustomFieldOptions(editorMode = 'full-page') {
	return {
		fieldOptions: {
			...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
			toolbarSticky: false,
			...{
				toolbarButtons: {
					moreMisc: {
						buttons: [
							'bold', 'strikeThrough', 'italic', 'underline', '|',
							'formatOL', 'formatUL', '|', 'insertLink', 'insertImage', '|', 'paragraphFormat', 'fontFamily', 'textColor', 'backgroundColor', '|', 'fontSize', 'align', 'indent', 'outdent', 'insertTable', 'insertHR', 'html', 'clearFormatting'
						],
						align: 'left',
						buttonsVisible: EDITOR_MODES_TO_NO_OF_BUTTONS[editorMode]
					}
				},
				hasCustomEvents: true,
				customEventsArray: [
					{ event: 'handlePasteCleanupAndText', callback: null }
				]
			}
		}
	};
}

export { getFroalaCustomFieldOptions }
import { FROALA_TOOLBAR_OPTIONS_ALL } from 'freshservice/constants/froala-editor/all';

const EDITOR_SELECTOR = '.conversation-editor .convo-body .convo-form';
const FROALA_TOOLBAR_OPTIONS_CONVERSATION_FORM = {
	fieldOptions: {
		...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
		...{
			richText: true,
			renderInPlace: true,
			linkAlwaysBlank: true,
			placeholderText: '',
			height: 400,
			tabSpaces: false,
			customEventsArray: [
				{'event': 'insertCannedResponse'},
				{'event': 'insertSolutionData'},
				{'event': 'insertSolutionUrl'},
				{'event': 'insertFreddySummary'},
				{'event': 'insertTemplateAndSignature'},
				{'event': 'insertQuotedText'},
				{'event': 'insertTemplate'},
				{'event': 'insertSignature'},
				{'event': 'insertNativeIntegrationData'},
				{'event': 'wrapFont'}
			],
			hasCustomEvents: true,
			// supported droppable file types from legacy ref - lib/uploaded_images_controller_methods.rb
			dragAllowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/bmp', 'image/tiff'],
			retainCursorPosition: true,
			parseCannedResponsePlaceholders: true,
			toolbarButtons : [
				'bold', 'italic', 'underline', 'align', 'formatOL', 'formatUL',
				'textColor', 'backgroundColor',
				'insertLink', 'insertImage', 'clearFormatting'
			],
			events: {
				focus: function () {
					document.querySelector(EDITOR_SELECTOR).classList.add('focus');
				},
				'commands.after': function(cmd) {
					// To remove link text selection after link create/update in insert link popup
					if (cmd === 'linkInsert') {
						let linkElement = this.link.get();
						let selection = window.getSelection();
						let range = document.createRange();
						if(selection && linkElement) {
							let startOffset = linkElement.childNodes?.length;
							range.setStart(linkElement, startOffset);
							selection.removeAllRanges();
							selection.addRange(range);
						}
					}
					// To handle position of edit/update link popup.
					if (cmd === 'linkEdit') {
						const popup = document.querySelector('.fr-popup.fr-active'); // popup --> linkEditPopup
						const popupRect = popup.getBoundingClientRect();
						const editableArea = document.querySelector('[data-test-field-name="body"] .fr-element');
						const editableAreaRect = editableArea.getBoundingClientRect();
						const docDirection = getComputedStyle(document.body).direction;

						if (docDirection === 'ltr' && (popupRect.left < editableAreaRect.left)) {
							const popupLeft = editableAreaRect.left - popup.offsetParent.getBoundingClientRect().left;
							popup.style.left = `${popupLeft}px`;
						} else if (docDirection === 'rtl' && (popupRect.right > editableAreaRect.right)) {
							const popupLeft = document.documentElement.clientWidth - (popup.offsetParent.getBoundingClientRect().right - editableAreaRect.right) - popupRect.width;
							popup.style.left = `${popupLeft}px`;
						}
					}
				}
			}
		}
	}
};``

export {
	FROALA_TOOLBAR_OPTIONS_CONVERSATION_FORM
}

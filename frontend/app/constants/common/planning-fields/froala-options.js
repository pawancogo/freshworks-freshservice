import { FROALA_TOOLBAR_OPTIONS_ALL } from "freshservice/constants/froala-editor/all";

const PLANNING_FIELDS_FROALA_TOOLBAR_OPTIONS = {
	fieldOptions: {
		...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
		...{
			focusOnInit: true,
			closestParentToScrollTo: '.planning-field',
			richText: true,
			renderInPlace: true,
			placeholderText: '',
			height: 204,
			tabSpaces: false,
			useDivOnEnter: true,
			skipEmptyBR: true,
			// supported droppable file types from legacy ref - lib/uploaded_images_controller_methods.rb
			dragAllowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/bmp', 'image/tiff'],
			toolbarButtons : [
				'bold', 'italic', 'underline', 'formatOL', 'formatUL', 'outdent', 'indent',
				'textColor', 'backgroundColor', 'insertLink', 'insertImage', 'clearFormatting'
			],
			hasCustomEvents: true,
			customEventsArray: [
				{ event: 'handlePasteCleanupAndText', callback: null }
			]
		}
	}
};

function commandsAfter(cmd) {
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
	else if (cmd === 'linkEdit') {
		const popup = document.querySelector('.fr-popup.fr-active'); // popup --> linkEditPopup
		if(popup) {
			const popupRect = popup.getBoundingClientRect();
			const editableArea = this.$el[0];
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

export {
	PLANNING_FIELDS_FROALA_TOOLBAR_OPTIONS,
	commandsAfter,
}

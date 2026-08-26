import { TEMPLATE_CURSOR_IMAGE_SELECTOR, TEMPLATE_CURSOR_IMAGE } from 'freshservice/constants/froala-editor/all';
import { next } from '@ember/runloop';
import { convertTinyMceVideos, convertTinyMceCodeBlocks, convertTinyMceTables, convertTinyMceImageCaptions, detectContentOrigin, stampContentOrigin } from 'freshservice/utils/tiny-to-froala-compat-parsers';

/*this method will remove the default copy behaviour froala editor of adding keys in local stoarge and
and using the saved value to paste it which causes issues even in different tab froala editor
Issue raised at froal forum: https://github.com/froala/wysiwyg-editor/issues/4552,
https://github.com/froala/wysiwyg-editor/issues/3806
*/
const removeDefaultFroalaCopyBehaviour = () =>{
	localStorage.removeItem("fr-copied-html");
	localStorage.removeItem("fr-copied-text");
};

// Inserts cursor div in current cursor position using which after the current runloop it will restore the cursor position
const saveAndRestoreCursorPosition = (editor, conversationService) => {
	if (editor && conversationService) {
		let cursorImg = document.querySelector(TEMPLATE_CURSOR_IMAGE_SELECTOR);
		if (!cursorImg) editor.html.insert(TEMPLATE_CURSOR_IMAGE); // If there are no placeholder for cursor, we will insert the dummy div for saving the cursor position. In case of reply template placeholder will be available(Set from reply template)

		next(() => {
			let cursorImg = document.querySelector(TEMPLATE_CURSOR_IMAGE_SELECTOR);
			if (cursorImg) {
				conversationService.setCursorPositionAtEnd(cursorImg);

				const cursorRange = document.createRange();
				cursorRange.selectNode(cursorImg);
				cursorRange.deleteContents();
			}
		});
	}
}



const convertTinyMceContentToFroala = (editor) => {
	if (!editor) return;

	const editorEl = editor.$el?.[0];
	if (!editorEl) return;

	const origin = detectContentOrigin(editorEl.innerHTML);

	if (origin !== 'froala') {
		convertTinyMceVideos(editorEl);
		convertTinyMceCodeBlocks(editorEl);
		convertTinyMceTables(editorEl);
		convertTinyMceImageCaptions(editorEl);
	}

	const html = editor.html.get();
	if (html) {
		editor.html.set(stampContentOrigin(html, 'froala'));
	}
};

export {
	removeDefaultFroalaCopyBehaviour,
	saveAndRestoreCursorPosition,
	convertTinyMceContentToFroala
}

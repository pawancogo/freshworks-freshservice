import { tracked } from '@glimmer/tracking';

export default class FroalaModifier {
	@tracked editor = null;
	@tracked selectionInfo = null;

	get isContentSelected() {
		return !!this.editor.selection.text();
	}

	constructor(editor) {
		this.editor = editor;
	}

	getSelectedContent() {
		if (!this.isContentSelected) {
			this.selectAllContent();
		}
		return this.editor.selection.text();
	}

	replaceSelectedContent(replacementText) {
		const filteredReplacementText = replacementText.replaceAll('\n', '<br>');
		this.editor.html.insert(filteredReplacementText);
		this.editor.events.focus();
	}

	selectAllContent() {
		this.editor.commands.selectAll();
	}
}

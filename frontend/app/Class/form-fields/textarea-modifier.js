import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
export default class TextareaModifier {
	@tracked editor = null;
	@tracked selectionStart = null;
	@tracked selectionEnd = null;
	@tracked undoState = null;
	@tracked redoState = null;

	constructor(editor) {
		this.editor = editor;
		this.editor.addEventListener('blur', this.handleBlur);
		this.editor.addEventListener('input', this.inputListener);
		this.editor.addEventListener('keydown', this.keydownListener);
	}

	getSelectedContent() {
		return this.editor.value.substring(this.selectionStart, this.selectionEnd);
	}

	keydownListener = (event) => {
		this.handleUndoRedo(event);
	};

	inputListener = () => {
		this.undoState = null;
	};

	replaceSelectedContent(replacementText) {
		const currentText = this.editor.value;
		const newText =
			currentText.substring(0, this.selectionStart) +
			replacementText +
			currentText.substring(this.selectionEnd);

		/* Set the undo state before replacing the editor text */
		this.undoState = currentText;

		/* Set the updated value and adjust the cursor position */
		this.editor.value = newText;
		this.editor.dispatchEvent(new Event('change', { bubbles: true }));
		this.editor.focus();
	}

	highlighSelectedText() {
		this.editor?.setSelectionRange(this.selectionStart, this.selectionEnd);
		this.editor?.focus();
	}

	disableEditor() {
		this.editor.readOnly = true;
		this.editor.classList.add('enhancing-content');
	}

	enableEditor() {
		this.editor.readOnly = false;
		this.editor.classList.remove('enhancing-content');
	}

	@action
	handleUndoRedo(event) {
		/* check for undo */
		if (
			(event.metaKey || event.ctrlKey) &&
			event.key === 'z' &&
			this.undoState
		) {
			this.redoState = this.editor.value;
			this.editor.value = this.undoState;
			//To update the model value
			this.editor.dispatchEvent(new Event('change', { bubbles: true }));
			this.undoState = null;
		}

		/* check for redo */
		if (
			(((event.metaKey || event.ctrlKey) &&
				event.shiftKey &&
				event.key === 'z') ||
				((event.metaKey || event.ctrlKey) && event.key === 'y')) &&
			this.redoState
		) {
			this.undoState = this.editor.value;
			this.editor.value = this.redoState;
			//To update the model value
			this.editor.dispatchEvent(new Event('change', { bubbles: true }));
			this.redoState = null;

			/* Preventing editor redo event as it's not working as expected after 
			replacement of editor value (no impacts on editor default behavior) */
			event.preventDefault();
		}
	}

	@action
	handleBlur() {
		if (this.editor?.selectionStart !== this.editor?.selectionEnd) {
			this.selectionStart = this.editor?.selectionStart;
			this.selectionEnd = this.editor?.selectionEnd;
		} else {
			this.selectionStart = 0;
			this.selectionEnd = this.editor?.value?.length;
		}
	}

	destroy() {
		/* Remove the event listener during destruction */
		this.editor.removeEventListener('blur', this.handleBlur);
		this.editor.removeEventListener('keydown', this.keydownListener);
		this.editor.removeEventListener('input', this.inputListener);
	}
}

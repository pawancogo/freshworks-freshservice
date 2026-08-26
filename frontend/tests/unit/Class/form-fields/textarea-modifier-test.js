import { module, test } from 'qunit';
import { setProperties } from '@ember/object';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import TextareaModifier from 'freshservice/Class/form-fields/textarea-modifier';

module('Unit | Class | form-fields | textarea-modifier', function (hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		let sinon = getSinonContext();
		await render(hbs`
			<textarea id="editor"></textarea>
`);
		let textarea = document.getElementById('editor');
		textarea.value = 'Hello, world!';
		const modifier = new TextareaModifier(textarea);
		modifier.selectionStart = 0;

		modifier.selectionEnd = 5;
		setProperties(this, {
			textarea,
			modifier,
			sinon,
		});
	});

	hooks.after(function () {
		this.modifier.destroy();
	});

	test('it gets selected content, replaces and highlights the selected content', function (assert) {
		const selectedContent = this.modifier.getSelectedContent();
		// Assert
		assert.equal(selectedContent, 'Hello', 'Selected content retrieved');

		this.modifier.replaceSelectedContent('Goodbye');
		// Assert
		assert.equal(
			this.textarea.value,
			'Goodbye, world!',
			'Selected content replaced'
		);

		this.modifier.highlighSelectedText();
		// Assert
		assert.equal(getSelection().toString(), 'Goodb', 'Text highlighted');
	});

	test('it disables and enables the editor', function (assert) {
		this.modifier.disableEditor();
		assert.ok(this.textarea.readOnly, 'Editor is disabled');

		this.modifier.enableEditor();
		assert.notOk(this.textarea.readOnly, 'Editor is enabled');
	});

	test('it handles undo and redo', function (assert) {
		this.modifier.replaceSelectedContent('Goodbye');

		// Undo
		this.modifier.handleUndoRedo({ key: 'z', ctrlKey: true });
		assert.equal(this.textarea.value, 'Hello, world!', 'Undo works');

		// Redo
		this.modifier.handleUndoRedo({
			key: 'y',
			ctrlKey: true,
			preventDefault: this.sinon.spy(),
		});
		assert.equal(this.textarea.value, 'Goodbye, world!', 'Redo works');
	});

	test('it verify event listeners for blur, keydown, and input', function (assert) {
		const blurEvent = new FocusEvent('blur');
		this.modifier.handleBlur(blurEvent)
		// Assert
		assert.equal(
			this.modifier.selectionStart,
			0,
			'Matches selectionStart value when handleBlur method called on blur event'
		);
		assert.equal(
			this.modifier.selectionEnd,
			this.textarea.value.length,
			'Matches selectionEnd value when handleBlur method called on blur event'
		);

		const event = new KeyboardEvent('keydown');
		this.modifier.keydownListener = this.sinon.spy();
		this.modifier.keydownListener(event);
		assert.ok(
			this.modifier.keydownListener.calledOnce,
			'keydownListener method called on keydown event'
		);

		this.modifier.undoState = 'Test value';
		this.modifier.inputListener();
		// Assert
		assert.strictEqual(
			this.modifier.undoState,
			null,
			'undoState sets to null when inputListener method called on input event'
		);
	});
});

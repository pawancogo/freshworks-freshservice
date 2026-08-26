import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import FroalaModifier from 'freshservice/Class/form-fields/froala-modifier';

module('Unit | Class | form-fields | froala-modifier', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		let sinon = getSinonContext();
		this.editor = {
			selection: {
				text: sinon.stub(),
			},
			html: {
				insert: sinon.stub(),
			},
			events: {
				focus: sinon.stub(),
			},
			commands: {
				selectAll: sinon.stub(),
			},
		};
		this.modifier = new FroalaModifier(this.editor);
	});

	test('getSelectedContent returns content when selected, and empty string otherwise', function (assert) {
		this.modifier.selectAllContent();
		// Assert
		assert.ok(
			this.editor.commands.selectAll.calledOnce,
			'Returns when all content is selected'
		);

		this.editor.selection.text.returns('Test data');
		let selectedContent = this.modifier.getSelectedContent();
		// Assert
		assert.equal(
			selectedContent,
			'Test data',
			'Returns selected content when content is selected'
		);

		this.editor.selection.text.returns('');
		selectedContent = this.modifier.getSelectedContent();
		// Assert
		assert.equal(
			selectedContent,
			'',
			'Returns empty string when no content is selected'
		);
	});

	test('replaceSelectedContent replaces selected content with given replacement text', function (assert) {
		this.editor.selection.text.returns('Test');
		const replacementText = 'Replacement text';
		this.modifier.replaceSelectedContent(replacementText);

		// Assert
		assert.ok(
			this.editor.html.insert.calledOnceWithExactly(replacementText),
			'insert method called with replacement text'
		);
		assert.ok(this.editor.events.focus.calledOnce, 'focus event triggered');
	});
});

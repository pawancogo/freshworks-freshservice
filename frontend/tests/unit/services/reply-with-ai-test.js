import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';

module('Unit | Service | reply-with-ai', function (hooks) {
	setupTest(hooks);

	let service, sandbox, mockEditorInstance;

	hooks.beforeEach(function () {
		service = this.owner.lookup('service:reply-with-ai');
		sandbox = sinon.createSandbox();

		mockEditorInstance = {
			editor: {
				html: {
					insert: sandbox.stub()
				},
				el: document.createElement('div')
			}
		};
	});

	hooks.afterEach(function () {
		const element = document.getElementById('reply-using-ai');
		if (element) {
			element.remove();
		}
		const customElement = document.getElementById('custom-test-id');
		if (customElement) {
			customElement.remove();
		}

		document.querySelectorAll('.fr-popup.fr-active').forEach(el => el.remove());
		document.querySelectorAll('.reply-using-ai-dropdown').forEach(el => el.remove());

		sandbox.restore();
	});

	test('it exists', function (assert) {
		assert.ok(service, 'service exists');
	});

	test('initial state is correct', function (assert) {
		assert.strictEqual(service.respcontent, null, 'respcontent is initially null');
		assert.strictEqual(service._elementRef, null, '_elementRef is initially null');
	});

	module('addGhostReply', function () {
		test('creates new ghost reply element when it does not exist', function (assert) {
			const elementId = 'test-reply-ai';

			service.addGhostReply(mockEditorInstance, elementId);

			assert.ok(mockEditorInstance.editor.html.insert.calledOnce, 'html.insert was called');
			assert.ok(
				mockEditorInstance.editor.html.insert.calledWith(
					`<div data-test-id="${elementId}" id="${elementId}" contenteditable="false"></div>`,
					false
				),
				'html.insert called with correct parameters'
			);
			assert.strictEqual(service.respcontent, 'set generated text', 'respcontent is set to default value');
			assert.strictEqual(service._editorInstance, mockEditorInstance, 'editor instance is stored');
		});

		test('uses existing ghost reply element when it already exists', function (assert) {
			const elementId = 'existing-reply-ai';
			const existingElement = document.createElement('div');
			existingElement.id = elementId;
			document.body.appendChild(existingElement);

			service.addGhostReply(mockEditorInstance, elementId);

			assert.notOk(mockEditorInstance.editor.html.insert.called, 'html.insert was not called');
			assert.strictEqual(service._elementRef, existingElement, '_elementRef points to existing element');

			existingElement.remove();
		});

		test('uses default elementId when not provided', function (assert) {
			service.addGhostReply(mockEditorInstance);

			assert.ok(
				mockEditorInstance.editor.html.insert.calledWith(
					'<div data-test-id="reply-using-ai" id="reply-using-ai" contenteditable="false"></div>',
					false
				),
				'uses default elementId'
			);
		});
	});

	module('removeGhostReply', function () {
		test('removes ghost reply element and cleans up', function (assert) {
			const elementId = 'test-remove-ai';
			const element = document.createElement('div');
			element.id = elementId;
			document.body.appendChild(element);

			service._editorInstance = mockEditorInstance;

			service.removeGhostReply(elementId);

			assert.strictEqual(service.respcontent, null, 'respcontent is reset to null');
			assert.strictEqual(service._elementRef, null, '_elementRef is reset');
		});

		test('returns early when element does not exist', function (assert) {
			service.removeGhostReply('non-existent-id');

			assert.strictEqual(service.respcontent, null, 'respcontent is reset');
		});

		test('handles missing editor instance gracefully', function (assert) {
			const elementId = 'test-missing-editor';
			const element = document.createElement('div');
			element.id = elementId;
			document.body.appendChild(element);

			service._editorInstance = null;

			assert.ok(() => service.removeGhostReply(elementId), 'does not throw when editor instance is missing');
		});

		test('uses default elementId when not provided', function (assert) {
			const element = document.createElement('div');
			element.id = 'reply-using-ai';
			document.body.appendChild(element);

			service.removeGhostReply();

			assert.notOk(document.getElementById('reply-using-ai'), 'default element is removed');
		});

		function pasteIntoGhost(pastedHtml) {
			const parent = document.createElement('div');
			document.body.appendChild(parent);
			parent.innerHTML = `<div id="reply-using-ai" contenteditable="false"><button class="reply-using-ai-button">Reply using AI</button>${pastedHtml}</div>`;
			return parent;
		}

		test('removeGhostReply preserves pasted text', function (assert) {
			const parent = pasteIntoGhost('Hello');
			service.removeGhostReply('reply-using-ai');
			assert.notOk(parent.querySelector('#reply-using-ai'), 'ghost removed');
			assert.ok(parent.textContent.includes('Hello'), 'text preserved');
			parent.remove();
		});

		test('removeGhostReply preserves pasted image', function (assert) {
			const parent = pasteIntoGhost('<img src="data:image/png;base64," alt="pasted">');
			service.removeGhostReply('reply-using-ai');
			assert.notOk(parent.querySelector('#reply-using-ai'), 'ghost removed');
			assert.ok(parent.querySelector('img'), 'image preserved');
			parent.remove();
		});

		test('removeGhostReply preserves mixed content', function (assert) {
			const parent = pasteIntoGhost('Caption <img src="data:image/png;base64," alt="pasted">');
			service.removeGhostReply('reply-using-ai');
			assert.notOk(parent.querySelector('#reply-using-ai'), 'ghost removed');
			assert.ok(parent.textContent.includes('Caption'), 'text preserved');
			assert.ok(parent.querySelector('img'), 'image preserved');
			parent.remove();
		});
	});

	module('doesReplyWithAiExist', function () {
		test('returns true when element exists', function (assert) {
			const elementId = 'existing-test-id';
			const element = document.createElement('div');
			element.id = elementId;
			document.body.appendChild(element);

			const result = service.doesReplyWithAiExist(elementId);

			assert.ok(result, 'returns true for existing element');
			element.remove();
		});

		test('returns false when element does not exist', function (assert) {
			const result = service.doesReplyWithAiExist('non-existent-id');

			assert.notOk(result, 'returns false for non-existent element');
		});

		test('uses default elementId when not provided', function (assert) {
			const result = service.doesReplyWithAiExist();

			assert.notOk(result, 'returns false when default element does not exist');

			const element = document.createElement('div');
			element.id = 'reply-using-ai';
			document.body.appendChild(element);

			const resultWithElement = service.doesReplyWithAiExist();

			assert.ok(resultWithElement, 'returns true when default element exists');

			element.remove();
		});
	});

	module('sanitizeFroalaBody', function () {
		test('removes ghost reply div from HTML', function (assert) {
			const html = '<p>Some content</p><div id="reply-using-ai">Ghost content</div><p>More content</p>';
			const expected = '<p>Some content</p><p>More content</p>';

			const result = service.sanitizeFroalaBody(html);

			assert.strictEqual(result, expected, 'ghost reply div is removed');
		});

		test('removes ghost reply div with custom elementId', function (assert) {
			const html = '<p>Content</p><div id="custom-ai-id">Ghost content</div><p>More</p>';
			const expected = '<p>Content</p><p>More</p>';

			const result = service.sanitizeFroalaBody(html, 'custom-ai-id');

			assert.strictEqual(result, expected, 'custom ghost reply div is removed');
		});

		test('handles HTML with no ghost reply div', function (assert) {
			const html = '<p>Some content</p><p>More content</p>';

			const result = service.sanitizeFroalaBody(html);

			assert.strictEqual(result, html, 'HTML unchanged when no ghost reply div present');
		});

		test('removes ghost reply div with nested content', function (assert) {
			const html = '<p>Content</p><div id="reply-using-ai"><span>Nested</span><div>More nested</div></div><p>After</p>';
			const expected = '<p>Content</p><p>After</p>';

			const result = service.sanitizeFroalaBody(html);

			assert.strictEqual(result, expected, 'ghost reply div with nested content is removed');
		});
	});

	module('createEditorEvents', function () {
		test('returns object with correct event handlers', function (assert) {
			const events = service.createEditorEvents();

			assert.strictEqual(typeof events, 'object', 'returns an object');
			assert.strictEqual(typeof events['keypress'], 'function', 'keypress handler exists');
			assert.strictEqual(typeof events['commands.after'], 'function', 'commands.after handler exists');
		});

		module('commands.after event handler', function () {
			test('removes ghost reply when restricted command is used', function (assert) {
				const restrictedCommands = ['bold', 'italic'];
				const events = service.createEditorEvents(restrictedCommands);
				const removeGhostReplySpy = sandbox.spy(service, 'removeGhostReply');

				events['commands.after']('bold');

				assert.ok(removeGhostReplySpy.calledOnce, 'removeGhostReply called for restricted command');
			});

			test('does not remove ghost reply when unrestricted command is used', function (assert) {
				const restrictedCommands = ['bold', 'italic'];
				const events = service.createEditorEvents(restrictedCommands);
				const removeGhostReplySpy = sandbox.spy(service, 'removeGhostReply');

				events['commands.after']('underline');

				assert.notOk(removeGhostReplySpy.called, 'removeGhostReply not called for unrestricted command');
			});

			test('handles empty restricted commands array', function (assert) {
				const events = service.createEditorEvents([]);
				const removeGhostReplySpy = sandbox.spy(service, 'removeGhostReply');

				events['commands.after']('bold');

				assert.notOk(removeGhostReplySpy.called, 'removeGhostReply not called when no commands are restricted');
			});
		});
	});

	module('triggerDropdownState', function () {
		test('dispatches custom event with correct state', function (assert) {
			const dispatchEventSpy = sandbox.spy(document, 'dispatchEvent');

			service.triggerDropdownState('open');

			assert.ok(dispatchEventSpy.calledOnce, 'dispatchEvent called');
			const eventCall = dispatchEventSpy.getCall(0);
			const customEvent = eventCall.args[0];

			assert.strictEqual(customEvent.type, 'setReplyUsingAiDropdownState', 'correct event type');
			assert.strictEqual(customEvent.detail.state, 'open', 'correct state in event detail');
		});
	});

	module('_setupOutsideClickHandler', function () {
		test('sets up outside click handler that removes ghost reply when clicking outside froala', function (assert) {
			const froalaEditableDiv = document.createElement('div');
			document.body.appendChild(froalaEditableDiv);
			
			const removeGhostReplySpy = sandbox.spy(service, 'removeGhostReply');
			const addEventListenerSpy = sandbox.spy(document, 'addEventListener');
			
			service._setupOutsideClickHandler(froalaEditableDiv);
			
			assert.ok(addEventListenerSpy.calledWith('mousedown', service._outsideClickHandler), 'mousedown event listener added to document');

			const outsideElement = document.createElement('div');
			document.body.appendChild(outsideElement);
			
			const outsideClickEvent = new MouseEvent('mousedown', {
				target: outsideElement,
				bubbles: true
			});
			Object.defineProperty(outsideClickEvent, 'target', { value: outsideElement });
			
			document.dispatchEvent(outsideClickEvent);
			
			assert.ok(removeGhostReplySpy.calledOnce, 'removeGhostReply called when clicking outside froala');

			removeGhostReplySpy.resetHistory();
			
			const insideClickEvent = new MouseEvent('mousedown', {
				target: froalaEditableDiv,
				bubbles: true
			});
			Object.defineProperty(insideClickEvent, 'target', { value: froalaEditableDiv });
			
			document.dispatchEvent(insideClickEvent);
			
			assert.ok(removeGhostReplySpy.called, 'removeGhostReply should be called when clicking inside froala');

			froalaEditableDiv.remove();
			outsideElement.remove();
			document.removeEventListener('mousedown', service._outsideClickHandler);
		});
	})
});
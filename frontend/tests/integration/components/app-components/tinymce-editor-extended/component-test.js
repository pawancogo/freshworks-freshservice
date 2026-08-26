import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setOwner } from '@ember/application';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import {
	mountReactComponentForSelector,
	StubReactComponent,
} from 'freshservice/tests/lib/react-mfe-test-utils';
import {
	REACT_COMPONENTS_MAP,
	LIFECYCLE_EVENTS,
} from 'freshservice/constants/react/render-component-map';
import { MESSAGE_ACTIONS } from 'freshservice/constants/tinymce-editor/message-actions';

/**
 * Helpers for tests that exercise `editorModifier` without a real TinyMCE iframe or React `onInit`.
 *
 * - **Rendered tests** (`render` + `RenderReactComponent`) cover template wiring, props, and MFE
 *   lifecycle; they do not give you a TinyMCE `editor` instance—React would call `onInit` only in
 *   a full browser/MFE run.
 * - **Adapter tests** build a component instance with `createTinymceComponentInstance` and call
 *   `onEditorInit(null, fakeTinyMceEditor(...))` to simulate what TinyMCE would pass, plus
 *   `wireMessagePort` for the host↔MFE channel.
 */
function createTinymceComponentInstance(owner, args = {}) {
	const ComponentClass = owner.factoryFor(
		'component:app-components/tinymce-editor-extended'
	).class;
	const instance = Object.create(ComponentClass.prototype);
	setOwner(instance, owner);
	instance.args = {
		content: '',
		onContentChange: () => {},
		config: { toolbar: 'basic' },
		disabled: false,
		...args,
	};
	return instance;
}

function wireMessagePort(component) {
	const channel = new MessageChannel();
	const posted = [];
	channel.port1.onmessage = (e) => posted.push(e.data);
	component.onLifecycleEvent(
		{ action: LIFECYCLE_EVENTS.componentMounted },
		channel.port2
	);
	// Object.create(ComponentClass.prototype) can leave @tracked fields unset in some
	// Ember setups; ensure the port is wired so postMessage is not a no-op.
	if (component.editorMessagePort == null) {
		component.editorMessagePort = channel.port2;
	}
	return { posted };
}

/**
 * Minimal TinyMCE-shaped editor API for adapter tests. Override only what the scenario needs.
 *
 * @param {object} [options]
 * @param {string} [options.documentText] - `getContent({ format: 'text' })` full-document text
 * @param {boolean} [options.selectionCollapsed=true]
 * @param {string} [options.selectedText] - selected text when range is not collapsed
 * @param {object} [options.bookmark] - if set, `selection.getBookmark` returns this (stash flow)
 */
function fakeTinyMceEditor(options = {}) {
	const {
		documentText = '',
		selectionCollapsed = true,
		selectedText = '',
		bookmark,
	} = options;

	const selection = {
		isCollapsed: () => selectionCollapsed,
		getContent: selectionCollapsed
			? () => ''
			: ({ format }) => (format === 'text' ? selectedText : ''),
	};
	if (bookmark !== undefined) {
		selection.getBookmark = () => bookmark;
	} else if (!selectionCollapsed) {
		// getSelectedContent → stashEditorBookmark uses getBookmark(2, true)
		selection.getBookmark = () => ({ type: 2 });
	}

	return {
		getContent: ({ format }) => (format === 'text' ? documentText : ''),
		selection,
	};
}

/**
 * `dom.createRng` stub for fake editors used with `placeSelectionAtDocumentEnd` / selection APIs.
 */
function fakeTinyMceDomStub() {
	return {
		dom: {
			createRng: () => ({
				selectNodeContents: () => {},
				collapse: () => {},
			}),
		},
	};
}

function createMutableDocTinyMceEditor(options) {
	const {
		textContent = 'orig',
		initialHtml = '<p>orig</p>',
		selection: selectionOrFactory,
		undoManager,
		getBody,
		withDomStub = false,
	} = options;

	let docHtml = initialHtml;
	const setDocHtml = (html) => {
		docHtml = html;
	};

	const selection =
		typeof selectionOrFactory === 'function'
			? selectionOrFactory({ setDocHtml })
			: selectionOrFactory;

	const editor = {
		getContent: (opts) =>
			opts?.format === 'text' ? textContent : docHtml,
		setContent: setDocHtml,
		selection,
		focus: () => {},
		getBody: getBody ?? (() => document.createElement('div')),
	};
	if (undoManager) {
		editor.undoManager = undoManager;
	}
	if (withDomStub) {
		Object.assign(editor, fakeTinyMceDomStub());
	}
	return { editor, setDocHtml };
}

/**
 * `createTinymceComponentInstance` with `onContentChange` stub (replaceSelectedContent tests).
 */
function createTinymceWithContentChangeStub(owner, sinon, args = {}) {
	const onContentChange = sinon.stub();
	const component = createTinymceComponentInstance(owner, {
		onContentChange,
		...args,
	});
	return { component, onContentChange };
}

module(
	'Integration | Component | app-components/tinymce-editor-extended',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(function () {
			this.sinon = getSinonContext();
			this.selectorId =
				REACT_COMPONENTS_MAP.richTextEditorTinyMce.selectorId;

			stubCurrentAccount();

			stubCurrentUser({});

			this.onContentChange = this.sinon.stub();
			this.onEditorReady = this.sinon.stub();
			this.reactComponentStub = new StubReactComponent();
		});

		hooks.afterEach(function () {
			this.reactComponentStub.restore();
		});

		async function renderEditor(options = {}) {
			this.set('config', options.config ?? { toolbar: 'basic' });
			this.set('content', options.content ?? '<p>initial</p>');
			this.set('disabled', options.disabled ?? false);
			this.set('name', 'name' in options ? options.name : undefined);
			this.set('onContentChange', this.onContentChange);
			this.set('onEditorReady', this.onEditorReady);

			await render(hbs`
				<AppComponents::TinymceEditorExtended
					@config={{this.config}}
					@content={{this.content}}
					@onContentChange={{this.onContentChange}}
					@disabled={{this.disabled}}
					@name={{this.name}}
					@onEditorReady={{this.onEditorReady}}
				/>
			`);
		}

		/**
		 * Same host/MFE wiring as mountReactComponentForSelector, but attaches port1.onmessage
		 * before componentMounted so messages from syncDisabledStateInEditor are captured.
		 */
		async function simulateTinyMceMfeMounted(selectorId) {
			const channel = new MessageChannel();
			const hostMessages = [];
			window.dispatchEvent(
				new MessageEvent('message', {
					data: {
						type: 'fs-react-mfe-host-main-init',
						domElementSelectorId: `#${selectorId}`,
					},
					ports: [channel.port2],
				})
			);
			channel.port1.onmessage = (e) => {
				hostMessages.push(e.data);
			};
			channel.port1.postMessage({
				action: LIFECYCLE_EVENTS.componentMounted,
				payload: {
					message: 'Component Mounted',
					domElementSelectorId: `#${selectorId}`,
				},
			});
			await settled();
			return { channel, hostMessages };
		}

		test('it renders wrapper and RenderReactComponent container for TinyMCE MFE', async function (assert) {
			await renderEditor.bind(this)();

			assert
				.dom('[data-test-id="tinymce-editor-extended"]')
				.exists('Root wrapper is present');
			assert
				.dom(`#${this.selectorId}`)
				.exists('React mount container exists for rich text TinyMCE');
		});

		test('mergedEditorConfig appends @config.contentCss after account getTinyMceContentCss', function (assert) {
			const component = createTinymceComponentInstance(this.owner, {
				config: {
					toolbar: 'custom',
					contentCss: ['/override/editor-content.css'],
				},
			});
			assert.deepEqual(component.mergedEditorConfig.contentCss, [
				'/test/dew-styles/colors.css',
				'/test/dew-styles/numbers.css',
				'/override/editor-content.css',
			]);
		});

		test('mergedEditorConfig appends multiple page contentCss URLs from a string[]', function (assert) {
			const component = createTinymceComponentInstance(this.owner, {
				config: {
					toolbar: 'custom',
					contentCss: ['/page/a.css', '/page/b.css'],
				},
			});
			assert.deepEqual(component.mergedEditorConfig.contentCss, [
				'/test/dew-styles/colors.css',
				'/test/dew-styles/numbers.css',
				'/page/a.css',
				'/page/b.css',
			]);
		});

		test('StubReactComponent receives editor props mapped from Ember args', async function (assert) {
			await renderEditor.bind(this)({ name: 'body_html' });
			await mountReactComponentForSelector(this.selectorId);
			await settled();

			const props = this.reactComponentStub.capturedProps;
			assert.ok(props, 'React TinyMCE received props');
			assert.strictEqual(
				props.initialValue,
				'<p>initial</p>',
				'initialValue mirrors @content (uncontrolled TinyMCE)'
			);
			assert.strictEqual(props.name, 'body_html', '@name is passed');
			assert.false(props.disabled, 'disabled is passed');
			assert.deepEqual(
				props.config,
				{
					toolbar: 'basic',
					contentCss: [
						'/test/dew-styles/colors.css',
						'/test/dew-styles/numbers.css',
					],
				},
				'config is passed with account contentCss merged in'
			);
			assert.strictEqual(
				typeof props.onEditorChange,
				'function',
				'onEditorChange callback is passed'
			);
			assert.strictEqual(
				typeof props.onInit,
				'function',
				'onInit callback is passed'
			);
			assert.strictEqual(
				props.hosting,
				'self-hosted',
				'hosting defaults to self-hosted when the Redis key is unset'
			);
		});

		test('editorProps.hosting reflects currentAccount.tinyMceHostingMode = "cloud"', async function (assert) {
			stubCurrentAccount({
				accountData: {
					tinymce_editor_hosting_mode: 'cloud',
				},
			});

			await renderEditor.bind(this)();
			await mountReactComponentForSelector(this.selectorId);
			await settled();

			const props = this.reactComponentStub.capturedProps;
			assert.strictEqual(
				props.hosting,
				'cloud',
				'hosting forwards "cloud" from currentAccount.tinyMceHostingMode'
			);
		});

		test('default name is description when @name is not passed', async function (assert) {
			await renderEditor.bind(this)();
			await mountReactComponentForSelector(this.selectorId);
			await settled();

			const props = this.reactComponentStub.capturedProps;
			assert.strictEqual(props.name, 'description', 'default name is description');
		});

		test('onEditorInit calls onEditorReady with updateContent API', async function (assert) {
			await renderEditor.bind(this)();
			await mountReactComponentForSelector(this.selectorId);
			await settled();

			assert.notOk(
				this.onEditorReady.called,
				'onEditorReady is not invoked until TinyMCE fires onInit'
			);

			const { onInit } = this.reactComponentStub.capturedProps;
			onInit(null, fakeTinyMceEditor());
			await settled();

			assert.ok(
				this.onEditorReady.calledOnce,
				'onEditorReady is invoked after TinyMCE onInit'
			);
			const api = this.onEditorReady.firstCall.args[0];
			assert.ok(api, 'onEditorReady receives an API object');
			assert.strictEqual(
				typeof api.updateContent,
				'function',
				'API exposes updateContent'
			);
		});

		test('syncDisabledStateInEditor posts disable when @disabled is true after mount', async function (assert) {
			await renderEditor.bind(this)({ disabled: true });

			const { hostMessages } = await simulateTinyMceMfeMounted(this.selectorId);

			assert.ok(
				hostMessages.some(
					(m) => m.action === MESSAGE_ACTIONS.disableEditor
				),
				'editor posts disable message when disabled is true'
			);
		});

		test('syncDisabledStateInEditor posts enable when @disabled is false after mount', async function (assert) {
			await renderEditor.bind(this)();

			const { hostMessages } = await simulateTinyMceMfeMounted(this.selectorId);

			assert.ok(
				hostMessages.some(
					(m) => m.action === MESSAGE_ACTIONS.enableEditor
				),
				'editor posts enable message when disabled is false'
			);
		});

		test('onEditorReady fires only from TinyMCE onInit, not from MFE lifecycle messages', async function (assert) {
			await renderEditor.bind(this)();

			const { channel } = await simulateTinyMceMfeMounted(this.selectorId);

			assert.notOk(
				this.onEditorReady.called,
				'onEditorReady does not fire on componentMounted'
			);

			await channel.port1.postMessage({ action: LIFECYCLE_EVENTS.init });
			await settled();

			assert.notOk(
				this.onEditorReady.called,
				'onEditorReady does not fire on MFE init lifecycle'
			);

			const { onInit } = this.reactComponentStub.capturedProps;
			onInit(null, fakeTinyMceEditor());
			await settled();

			assert.ok(
				this.onEditorReady.calledOnce,
				'onEditorReady fires exactly once from TinyMCE onInit'
			);
		});

		test('editorModifier | getSelectedContent uses @content when editor instance is not set', function (assert) {
			const component = createTinymceComponentInstance(this.owner, {
				content: '<p>from args</p>',
			});
			component.editorBookmark = { stale: true };
			assert.strictEqual(
				component.editorModifier.getSelectedContent(),
				'<p>from args</p>'
			);
			assert.strictEqual(
				component.editorBookmark,
				null,
				'clears bookmark when there is no editor instance'
			);
		});

		test('editorModifier | getSelectedContent returns full document text when selection is collapsed', function (assert) {
			const component = createTinymceComponentInstance(this.owner, {
				content: '<p>ignored when editor set</p>',
			});
			component.editorBookmark = { stale: true };
			const editor = fakeTinyMceEditor({ documentText: 'whole doc' });
			component.onEditorInit(null, editor);
			assert.strictEqual(
				component.editorModifier.getSelectedContent(),
				'whole doc'
			);
			assert.strictEqual(
				component.editorBookmark,
				null,
				'clears bookmark for whole-document scope (no range selection)'
			);
		});

		test('editorModifier | getSelectedContent returns selected text when range is not collapsed', function (assert) {
			const component = createTinymceComponentInstance(this.owner, {
				content: '<p>fallback</p>',
			});
			const editor = fakeTinyMceEditor({
				documentText: 'whole doc',
				selectionCollapsed: false,
				selectedText: '  picked  ',
			});
			component.onEditorInit(null, editor);
			assert.strictEqual(
				component.editorModifier.getSelectedContent(),
				'  picked  '
			);
			assert.deepEqual(
				component.editorBookmark,
				{ type: 2 },
				'stashes bookmark only when there is non-empty selected text'
			);
		});

		test('editorModifier | replaceSelectedContent applies replace with stashed bookmark on editor', async function (assert) {
			const { component, onContentChange } = createTinymceWithContentChangeStub(
				this.owner,
				this.sinon
			);
			const bookmark = { type: 2 };
			const moveToBookmark = this.sinon.spy();
			const { editor } = createMutableDocTinyMceEditor({
				textContent: 'orig',
				initialHtml: '<p>orig</p>',
				selection: ({ setDocHtml }) => ({
					isCollapsed: () => true,
					// After moveToBookmark, selection has content → selection.setContent path
					getContent: () => '<em>sel</em>',
					getBookmark: () => bookmark,
					moveToBookmark,
					setContent: setDocHtml,
				}),
				withDomStub: true,
			});
			component.onEditorInit(null, editor);
			component.editorModifier.captureEditorBookmark();
			component.editorModifier.replaceSelectedContent('<p>replaced</p>');
			await settled();

			assert.ok(
				moveToBookmark.calledOnceWithExactly(bookmark),
				'restores stashed bookmark before replace'
			);
			assert.ok(
				onContentChange.calledWith('<p>replaced</p>'),
				'onContentChange receives final HTML'
			);
		});

		test('editorModifier | replaceSelectedContent uses setContent undo transaction when bookmark restored but selection html is empty', async function (assert) {
			const { component, onContentChange } = createTinymceWithContentChangeStub(
				this.owner,
				this.sinon
			);
			const bookmark = { type: 2 };
			const moveToBookmark = this.sinon.spy();
			const transact = this.sinon.spy((fn) => fn());
			const bodyEl = document.createElement('div');
			const select = this.sinon.spy();
			const selectionCollapse = this.sinon.spy();
			const { editor } = createMutableDocTinyMceEditor({
				textContent: 'orig',
				initialHtml: '<p>orig</p>',
				undoManager: { transact },
				getBody: () => bodyEl,
				withDomStub: true,
				selection: {
					isCollapsed: () => true,
					getContent: () => '',
					getBookmark: () => bookmark,
					moveToBookmark,
					select,
					collapse: selectionCollapse,
				},
			});
			component.onEditorInit(null, editor);
			component.editorModifier.captureEditorBookmark();
			component.editorModifier.replaceSelectedContent('<p>replaced</p>');
			await settled();

			assert.ok(
				moveToBookmark.calledOnceWithExactly(bookmark),
				'restores stashed bookmark before replace'
			);
			assert.ok(
				transact.calledOnce,
				'applySelectedContentUpdate full-doc branch uses setContentWithUndoTransaction'
			);
			assert.ok(
				onContentChange.calledWith('<p>replaced</p>'),
				'onContentChange receives final HTML'
			);
		});

		test('editorModifier | replaceSelectedContent full-document path when no selection (caret at end)', async function (assert) {
			const { component, onContentChange } = createTinymceWithContentChangeStub(
				this.owner,
				this.sinon
			);
			const bodyEl = document.createElement('div');
			bodyEl.appendChild(document.createTextNode(''));
			const select = this.sinon.spy();
			const selectionCollapse = this.sinon.spy();
			const transact = this.sinon.spy((fn) => fn());
			const { editor } = createMutableDocTinyMceEditor({
				textContent: 'empty',
				initialHtml: '<p>empty</p>',
				undoManager: { transact },
				getBody: () => bodyEl,
				selection: {
					isCollapsed: () => true,
					getContent: () => '',
					select,
					collapse: selectionCollapse,
				},
			});
			component.onEditorInit(null, editor);
			component.editorModifier.replaceSelectedContent('<p>append</p>');
			await settled();

			assert.ok(
				transact.calledOnce,
				'full-document replace wraps setContent in undoManager.transact'
			);
			assert.ok(
				select.calledOnceWithExactly(bodyEl, true),
				'selects body contents before collapsing to end'
			);
			assert.ok(
				selectionCollapse.calledOnceWithExactly(false),
				'collapse(false) moves caret to end of selection'
			);
			assert.ok(
				onContentChange.calledWith('<p>append</p>'),
				'onContentChange receives final HTML'
			);
		});

		test('editorModifier | disableEditor and enableEditor post to message channel', async function (assert) {
			const component = createTinymceComponentInstance(this.owner);
			const { posted } = wireMessagePort(component);
			component.onEditorInit(null, fakeTinyMceEditor());

			await settled();
			posted.length = 0;

			component.editorModifier.disableEditor();
			await settled();
			assert.ok(
				posted.some((m) => m.action === MESSAGE_ACTIONS.disableEditor),
				'disableEditor posts tinyMCEDisableEditor'
			);

			posted.length = 0;
			component.editorModifier.enableEditor();
			await settled();
			assert.ok(
				posted.some((m) => m.action === MESSAGE_ACTIONS.enableEditor),
				'enableEditor posts tinyMCEEnableEditor'
			);
		});

		test('writing assistant | customToolbarItemsNames maps and filters toolbar item names', function (assert) {
			const component = createTinymceComponentInstance(this.owner, {
				config: {
					toolbar: 'x',
					customToolbarItems: [
						{ name: 'writing-assistant' },
						{ name: undefined },
						{ type: 'placeholder' },
					],
				},
			});
			assert.deepEqual(component.customToolbarItemsNames, ['writing-assistant']);

			const noItems = createTinymceComponentInstance(this.owner, {
				config: { toolbar: 'x' },
			});
			assert.deepEqual(noItems.customToolbarItemsNames, []);
		});

		test('mergedEditorConfig filters writing-assistant placeholder by hasWritingAssistantEnabled', function (assert) {
			const configWithWaPlaceholder = {
				toolbar: 'x',
				customToolbarItems: [
					{ name: 'writing-assistant', type: 'placeholder' },
					{ name: 'other' },
				],
			};

			stubCurrentUser({ hasWritingAssistantEnabled: () => false });
			const waDisabled = createTinymceComponentInstance(this.owner, {
				config: configWithWaPlaceholder,
			});
			assert.deepEqual(
				waDisabled.customToolbarItemsNames,
				['other'],
				'WA placeholder item is dropped when Writing Assistant is disabled'
			);

			stubCurrentUser({ hasWritingAssistantEnabled: () => true });
			const waEnabled = createTinymceComponentInstance(this.owner, {
				config: configWithWaPlaceholder,
			});
			assert.deepEqual(
				waEnabled.customToolbarItemsNames,
				['writing-assistant', 'other'],
				'WA placeholder item is kept when Writing Assistant is enabled'
			);
		});

		test('writing assistant | disableWritingAssistSelect uses @content when editor not mounted', function (assert) {
			const empty = createTinymceComponentInstance(this.owner, { content: '' });
			assert.true(empty.disableWritingAssistSelect);
			const whitespace = createTinymceComponentInstance(this.owner, {
				content: '   ',
			});
			assert.true(whitespace.disableWritingAssistSelect);
			const hasText = createTinymceComponentInstance(this.owner, {
				content: '<p>a</p>',
			});
			assert.false(hasText.disableWritingAssistSelect);
		});

		test('writing assistant | disableWritingAssistSelect uses editor body text when instance exists', function (assert) {
			const c = createTinymceComponentInstance(this.owner, {
				content: '<p>fallback</p>',
			});
			c.onEditorInit(null, fakeTinyMceEditor({ documentText: '  ' }));
			assert.true(
				c.disableWritingAssistSelect,
				'whitespace-only body text disables WA select'
			);

			const c2 = createTinymceComponentInstance(this.owner, { content: '' });
			c2.onEditorInit(null, fakeTinyMceEditor({ documentText: 'body' }));
			assert.false(c2.disableWritingAssistSelect);
		});

		test('writing assistant | canShowWritingAssistant when WA enabled, toolbar item, portal, not disabled', function (assert) {
			stubCurrentUser({ hasWritingAssistantEnabled: () => true });

			const component = createTinymceComponentInstance(this.owner, {
				disabled: false,
				config: {
					customToolbarItems: [{ name: 'writing-assistant' }],
				},
			});
			assert.false(
				component.canShowWritingAssistant,
				'portal element not set until MFE message'
			);

			const portal = document.createElement('div');
			component.writingAssistantPortalElement = portal;
			assert.true(component.canShowWritingAssistant);
		});

		test('writing assistant | canShowWritingAssistant is false without toolbar item or when disabled', function (assert) {
			stubCurrentUser({ hasWritingAssistantEnabled: () => true });
			const portal = document.createElement('div');

			const wrongItem = createTinymceComponentInstance(this.owner, {
				disabled: false,
				config: {
					customToolbarItems: [{ name: 'other' }],
				},
			});
			wrongItem.writingAssistantPortalElement = portal;
			assert.false(wrongItem.canShowWritingAssistant);

			const disabled = createTinymceComponentInstance(this.owner, {
				disabled: true,
				config: {
					customToolbarItems: [{ name: 'writing-assistant' }],
				},
			});
			disabled.writingAssistantPortalElement = portal;
			assert.false(disabled.canShowWritingAssistant);
		});

		test('writing assistant | stashEditorBookmark clears when no editor instance', function (assert) {
			const component = createTinymceComponentInstance(this.owner);
			component.editorBookmark = { stale: true };
			component.stashEditorBookmark();
			assert.strictEqual(component.editorBookmark, null);
		});

		test('writing assistant | stashEditorBookmark catches when getBookmark throws', function (assert) {
			const component = createTinymceComponentInstance(this.owner);
			const editor = {
				getContent: () => '',
				selection: {
					getBookmark() {
						throw new Error('iframe not ready');
					},
				},
			};
			component.onEditorInit(null, editor);
			component.stashEditorBookmark();
			assert.strictEqual(component.editorBookmark, null);
		});

		test('writing assistant | onMessage sets portal from tinyMCECustomToolbarPlaceholderReady', function (assert) {
			assert.expect(1);
			const component = createTinymceComponentInstance(this.owner);

			const group = document.createElement('div');
			group.className = 'tox-toolbar__group';
			const btn = document.createElement('button');
			btn.setAttribute('data-mce-name', 'writing-assistant');
			group.appendChild(btn);
			document.body.appendChild(group);

			let portal;
			try {
				component.onMessage({
					action: 'tinyMCECustomToolbarPlaceholderReady',
					payload: { name: 'writing-assistant' },
				});
				portal = component.writingAssistantPortalElement;
				assert.strictEqual(
					portal,
					group,
					'portal is the .tox-toolbar__group ancestor of the WA button'
				);
			} finally {
				document.body.removeChild(group);
			}
		});

		test('writing assistant | onMessage ignores other placeholder names', function (assert) {
			const component = createTinymceComponentInstance(this.owner);
			component.writingAssistantPortalElement = null;
			component.onMessage({
				action: 'tinyMCECustomToolbarPlaceholderReady',
				payload: { name: 'other' },
			});
			assert.strictEqual(component.writingAssistantPortalElement, null);
		});

	}
);

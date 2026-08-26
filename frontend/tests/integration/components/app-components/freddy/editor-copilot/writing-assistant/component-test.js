import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import { setProperties } from '@ember/object';
import { render, triggerEvent, find } from '@ember/test-helpers';
import { setupIntl } from 'ember-intl/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { selectChoose } from 'ember-power-select/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { LANGUAGES } from 'freshservice/constants/common/languages';
import { OPTIONS } from 'freshservice/constants/app-components/freddy/editor-copilot/writing-assistant/freddy-writing-assistant';
import WritingAssistant from 'freshservice/tests/pages/components/app-components/freddy/editor-copilot/writing-assistant';
import {
	subscribeService,
	unSubscribeService,
} from 'freshservice/tests/integration/helpers/freddy/editor-copilot/writing-assistant';
import {
	addRtsMessageEndpoint,
	MOCK_EXPANDED_TEXT_MESSAGE_RESPONSE,
} from 'freshservice/tests/integration/helpers/freddy/editor-copilot/index';
import freddySuggestion from 'freshservice/tests/pages/components/module-tickets/freddy-suggestion';
import { ERROR_TRANSLATIONS_FOR_LOOKUP  } from 'freshservice/tests/constants/freddy';

const writingAssistant = create(WritingAssistant);
const STUB_ACCOUNT = {
	id: 1,
};

module(
	'Integration | Component | app-components | freddy | editor-copilot | writing-assistant',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks, ERROR_TRANSLATIONS_FOR_LOOKUP);
		setupSinonSandbox(hooks);
		setupIntl(hooks);

		let sinon;

		hooks.beforeEach(async function () {
			stubCurrentAccount(STUB_ACCOUNT);
			sinon = getSinonContext();
			const writingAssistantRTSService = this.owner.lookup(
				'service:sockets.writing-assistant-freddy-rts'
			);
			addRtsMessageEndpoint.call(this);
			let dangerFlashSpy = spyFlashMessage('danger');
			setProperties(this, {
				writingAssistantRTSService,
				editor: null,
				selectedLang: LANGUAGES.filter((lang) => lang.code === 'en'),
				setCopilotInProgress: sinon.spy(),
				disabled: false,
				isRichText: false,
				dangerFlashSpy,
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:sockets.writing-assistant-freddy-rts');
		});

		async function renderEditor() {
			await render(hbs`
			<textarea id="editor"></textarea>
`);
		}

		async function renderComponent() {
			await render(hbs`
			<AppComponents::Freddy::EditorCopilot::WritingAssistant
				@editor={{this.editor}}
				@language={{this.selectedLang}}
				@disabled={{this.disabled}}
				@setCopilotInProgress={{this.setCopilotInProgress}}
				@isRichText={{this.isRichText}}
				@hasFreddyIntentBasedResponse = {{true}}

			/>
`);
		}

		async function selectAndPerformWritingAssistantOperation() {
			subscribeService(this.writingAssistantRTSService);
			await renderEditor();
			this.editor = document.getElementById('editor');
			await renderComponent();
			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			// Selecting option as "Expand Text"
			await selectChoose(
				'.writing-assistant-dropdown',
				'.ember-power-select-option',
				0
			);
		}

		test('it renders in textarea editor', async function (assert) {
			await renderEditor();
			this.editor = document.getElementById('editor');
			await renderComponent();
			assert.ok(
				writingAssistant.writingAssistantContainer.isVisible,
				'Writing assistant is visible'
			);
		});

		test('it renders in froala editor', async function (assert) {
			assert.expect(4);
			let editor = await import('froala-editor');
			setProperties(this, {
				editor: editor,
				isRichText: true,
			});
			await renderComponent();
			assert.ok(
				writingAssistant.writingAssistantContainer.isVisible,
				'Writing assistant is visible'
			);
			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			let options = Array.from(
				writingAssistant.writingAssistantContainer
					.writingAssistantDropdownOptions
			).slice(0, 3);
			let expectedOptions = OPTIONS(this.intl);
			options.forEach((option, index) => {
				let optionName = expectedOptions[index].groupName
					? expectedOptions[index].groupName
					: expectedOptions[index].name;
				assert.equal(option.text, optionName, `Option ${index + 1} is correct`);
			});
		});

		test('it should perform interactions when writing Assistant is enabled', async function (assert) {
			subscribeService(this.writingAssistantRTSService);
			await renderEditor();
			this.editor = document.getElementById('editor');
			await renderComponent();
			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();

			// Selecting option as "Expand Text"
			await selectChoose(
				'.writing-assistant-dropdown',
				'.ember-power-select-option',
				0
			);
			assert.ok(
				this.setCopilotInProgress.calledWith(true),
				'setCopilotInProgress action was called with true argument'
			);
			assert.ok(
				this.setCopilotInProgress.calledWith(false),
				'setCopilotInProgress action was called with false argument'
			);
			const message = MOCK_EXPANDED_TEXT_MESSAGE_RESPONSE.message;
			const parsedMessage = JSON.parse(message);
			assert.equal(
				this.editor.value,
				parsedMessage.generated_text,
				'Expanded text operation has been performed'
			);
		});

		test('it renders when writing assistant is disabled', async function (assert) {
			subscribeService(this.writingAssistantRTSService);

			await renderEditor();
			this.editor = document.getElementById('editor');
			this.disabled = true;
			await renderComponent();
			let writingAssistantElement = find('.writing-assistant-trigger');
			await triggerEvent(writingAssistantElement, 'mouseenter');
			assert.ok(
				writingAssistant.writingAssistantContainer.writingAssistantTrigger
					.disabled
			);
		});

		test('should call endpoint with target_lang, when target language is passed', async function (assert) {
			const genAiRequestSpy = sinon.spy();
			this.server.post('/api/_/gen-ai/expand-text', (schema, request) => {
				genAiRequestSpy(JSON.parse(request.requestBody));
				return { success: true };
			});

			await selectAndPerformWritingAssistantOperation.call(this);
			setProperties(this, { targetLanguage: 'es' });
			await render(hbs`
                <AppComponents::Freddy::EditorCopilot::WritingAssistant
                    @editor={{this.editor}}
                    @language={{this.selectedLang}}
                    @disabled={{this.disabled}}
                    @setCopilotInProgress={{this.setCopilotInProgress}}
                    @isRichText={{this.isRichText}}
                    @targetLanguage={{this.targetLanguage}}
                />
            `);

			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			// Selecting option as "Expand Text"
			await selectChoose(
				'.writing-assistant-dropdown',
				'.ember-power-select-option',
				0
			);

			assert.ok(genAiRequestSpy.calledWithMatch({ target_lang: 'es' }), 'target_lang sent as "es"');
		});

		test('should throw error banner when selected text has empty string', async function (assert) {
			unSubscribeService(this.writingAssistantRTSService);
			this.server.internalServerError = true;

			subscribeService(this.writingAssistantRTSService);
			await renderEditor();
			this.editor = document.getElementById('editor');

			await render(hbs`
				<AppComponents::Freddy::EditorCopilot::WritingAssistant
					@editor={{this.editor}}
					@language={{this.selectedLang}}
					@disabled={{this.disabled}}
					@setCopilotInProgress={{this.setCopilotInProgress}}
					@isRichText={{this.isRichText}}
					@hasFreddyIntentBasedResponse = {{true}}
				/>
			`);

			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			// Selecting option as "Expand Text"
			await selectChoose(
				'.writing-assistant-dropdown',
				'.ember-power-select-option',
				0
			);

			assert.ok(freddySuggestion.refineErrorBannerExists, 'Refine error visible');
			await freddySuggestion.generateResponseErrorExit();

			assert.notOk(freddySuggestion.refineErrorBannerExists, 'Refine response error not visible');
		});

		test("should throw an error on rts failure", async function(assert) {
			this.server.emptyResponse = true;
			await selectAndPerformWritingAssistantOperation.call(this);
			await render(hbs`
					<AppComponents::Freddy::EditorCopilot::WritingAssistant
							@editor={{this.editor}}
							@language={{this.selectedLang}}
							@disabled={{this.disabled}}
							@setCopilotInProgress={{this.setCopilotInProgress}}
							@isRichText={{this.isRichText}}
							@targetLanguage={{this.targetLanguage}}
					/>
			`);

			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			// Selecting option as "Expand Text"
			await selectChoose(".writing-assistant-dropdown", ".ember-power-select-option", 0);

			assert.ok(freddySuggestion.refineErrorBannerExists, "Should display the error banner when received invalid response from RTS");
			this.server.emptyResponse = false;
		});

		test("should throw an error on rts json failure", async function(assert) {
			this.server.invalidResopnse = true;
			await selectAndPerformWritingAssistantOperation.call(this);

			await render(hbs`
					<AppComponents::Freddy::EditorCopilot::WritingAssistant
						@editor={{this.editor}}
						@language={{this.selectedLang}}
						@disabled={{this.disabled}}
						@setCopilotInProgress={{this.setCopilotInProgress}}
						@isRichText={{this.isRichText}}
						@targetLanguage={{this.targetLanguage}}
					/>
			`);

			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			// Selecting option as "Expand Text"
			await selectChoose(".writing-assistant-dropdown", ".ember-power-select-option", 0);

			assert.ok(freddySuggestion.refineErrorBannerExists, "Should display the error banner when the JSON parse fails");
			this.server.invalidResopnse = false;
		});

		test("should throw content policy violation error", async function(assert) {
			this.server.policyViolationError = true;
			await renderEditor();
			this.editor = document.getElementById('editor');
			await selectAndPerformWritingAssistantOperation.call(this);

			await render(hbs`
				<AppComponents::Freddy::EditorCopilot::WritingAssistant
						@editor={{this.editor}}
						@language={{this.selectedLang}}
						@disabled={{this.disabled}}
						@setCopilotInProgress={{this.setCopilotInProgress}}
						@isRichText={{this.isRichText}}
						@targetLanguage={{this.targetLanguage}}
				/>
			`);

			this.editor.value = "Test Data";
			this.editor.dispatchEvent(new Event('blur', { bubbles: true }));

			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			await selectChoose(".writing-assistant-dropdown", ".ember-power-select-option", 0);

			assert.ok(freddySuggestion.refineErrorBannerExists, "should display the error banner when the RTS responds with a content policy violation error");
			assert.ok(freddySuggestion.refineErrorText.includes(ERROR_TRANSLATIONS_FOR_LOOKUP.freddy_ai_common.errors.responsible_ai_policy_violation), "Should display content policy violation error message");
			this.server.policyViolationError = false;
		});

		test('TinyMCE: refine error uses danger flash and does not render inline banner', async function (assert) {
			unSubscribeService(this.writingAssistantRTSService);
			this.server.internalServerError = true;
			subscribeService(this.writingAssistantRTSService);
			await renderEditor();
			this.editor = document.getElementById('editor');
			this.mockEditorModifier = {
				getSelectedContent: () => '',
				disableEditor() {},
				enableEditor() {},
				replaceSelectedContent() {},
				destroy() {},
			};

			await render(hbs`
				<AppComponents::Freddy::EditorCopilot::WritingAssistant
					@editor={{this.editor}}
					@editorModifier={{this.mockEditorModifier}}
					@language={{this.selectedLang}}
					@disabled={{this.disabled}}
					@setCopilotInProgress={{this.setCopilotInProgress}}
					@isRichText={{true}}
					@isTinyMceEditor={{true}}
					@hasFreddyIntentBasedResponse={{true}}
				/>
			`);

			this.dangerFlashSpy.resetHistory();

			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			await selectChoose(
				'.writing-assistant-dropdown',
				'.ember-power-select-option',
				0,
			);

			assert.ok(this.dangerFlashSpy.calledOnce, 'TinyMCE path shows danger flash');
			assert.ok(
				this.dangerFlashSpy.calledWith(
					this.intl.t('fs.freddy_editor_copilot.writing_assistant.errors.no_text'),
					{ sticky: true },
				),
			);
			assert.dom('[data-test-id="refine-error-banner"]').doesNotExist('no inline refine banner for TinyMCE');
			this.server.internalServerError = false;
		});

		test('TinyMCE: refine error flash adds retry link when selection is non-empty', async function (assert) {
			unSubscribeService(this.writingAssistantRTSService);
			this.server.internalServerError = true;
			subscribeService(this.writingAssistantRTSService);
			await renderEditor();
			this.editor = document.getElementById('editor');
			this.mockEditorModifier = {
				getSelectedContent: () => 'hello',
				disableEditor() {},
				enableEditor() {},
				replaceSelectedContent() {},
				destroy() {},
			};

			await render(hbs`
				<AppComponents::Freddy::EditorCopilot::WritingAssistant
					@editor={{this.editor}}
					@editorModifier={{this.mockEditorModifier}}
					@language={{this.selectedLang}}
					@disabled={{this.disabled}}
					@setCopilotInProgress={{this.setCopilotInProgress}}
					@isRichText={{true}}
					@isTinyMceEditor={{true}}
					@hasFreddyIntentBasedResponse={{true}}
				/>
			`);

			this.dangerFlashSpy.resetHistory();

			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			await selectChoose(
				'.writing-assistant-dropdown',
				'.ember-power-select-option',
				0,
			);

			assert.ok(this.dangerFlashSpy.calledOnce, 'TinyMCE path shows danger flash');
			const [msg, opts] = this.dangerFlashSpy.firstCall.args;
			assert.strictEqual(
				msg,
				this.intl.t('fs.freddy_editor_copilot.writing_assistant.errors.expand_text'),
				'same error copy as non-TinyMCE expand failure',
			);
			assert.true(opts.sticky, 'flash is sticky');
			assert.true(Boolean(opts.link), 'retry presented as flash link action');
			assert.strictEqual(opts.link.text, this.intl.t('fs.tickets.conversations.retry'));
			assert.strictEqual(typeof opts.link.action, 'function');
			this.server.internalServerError = false;
		});

		test('should call metrics API with correct payload when AI text is applied', async function (assert) {
			stubCurrentAccount({
				...STUB_ACCOUNT
			});

			const freddyAddonsService = this.owner.lookup('service:freddy/addon');
			const performSpy = sinon.spy(freddyAddonsService.logMetricsApi, 'perform');

			subscribeService(this.writingAssistantRTSService);
			await renderEditor();
			this.editor = document.getElementById('editor');

			setProperties(this, {
				metricsPayload: {
					module_name: 'Ticket',
					module_id: '123'
				}
			});

			await render(hbs`
				<AppComponents::Freddy::EditorCopilot::WritingAssistant
					@editor={{this.editor}}
					@language={{this.selectedLang}}
					@disabled={{this.disabled}}
					@setCopilotInProgress={{this.setCopilotInProgress}}
					@isRichText={{this.isRichText}}
					@hasFreddyIntentBasedResponse={{true}}
					@metricsPayload={{this.metricsPayload}}
				/>
			`);

			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			// Selecting option as "Expand Text"
			await selectChoose(
				'.writing-assistant-dropdown',
				'.ember-power-select-option',
				0
			);

			assert.ok(performSpy.calledOnce, 'Metrics API was called once for suggested_response_accepted');
			assert.deepEqual(performSpy.firstCall.args[0], {
				path: '/writing_assistant/click',
				payload: {
					module_name: 'Ticket',
					module_id: '123',
					feature_name: 'writing_assistant',
					event_type: 'click',
					metric_type: 'suggested_response_accepted',
					intent: 'expand_text'
				}
			}, 'Metrics call payload is correct with intent');
		});

		test('uses @editorModifier from args when provided in setEditorModifier', async function (assert) {
			subscribeService(this.writingAssistantRTSService);
			await renderEditor();
			this.editor = document.getElementById('editor');

			const customModifier = {
				getSelectedContent: sinon.stub().returns('Test Data'),
				disableEditor: sinon.stub(),
				enableEditor: sinon.stub(),
				replaceSelectedContent: sinon.stub(),
				destroy: sinon.stub(),
			};

			setProperties(this, {
				editorModifier: customModifier,
				isRichText: true,
			});

			await render(hbs`
				<AppComponents::Freddy::EditorCopilot::WritingAssistant
					@editor={{this.editor}}
					@editorModifier={{this.editorModifier}}
					@language={{this.selectedLang}}
					@disabled={{this.disabled}}
					@setCopilotInProgress={{this.setCopilotInProgress}}
					@isRichText={{this.isRichText}}
					@hasFreddyIntentBasedResponse={{true}}
				/>
			`);

			await writingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			await selectChoose(
				'.writing-assistant-dropdown',
				'.ember-power-select-option',
				0
			);

			assert.ok(
				customModifier.getSelectedContent.called,
				'getSelectedContent runs on the passed @editorModifier'
			);
			assert.ok(
				customModifier.disableEditor.called,
				'disableEditor runs on the passed @editorModifier'
			);
			assert.ok(
				customModifier.replaceSelectedContent.calledOnce,
				'replaceSelectedContent runs on the passed @editorModifier after RTS success'
			);
			assert.ok(
				customModifier.enableEditor.called,
				'enableEditor runs on the passed @editorModifier when flow completes'
			);
		});
	}
);
// Avoid writing timeout test case because it will pause the tests for 30 seconds.

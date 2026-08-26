import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';
import { create, text, isVisible } from 'ember-cli-page-object';
import { setProperties } from '@ember/object';
import { render, find } from '@ember/test-helpers';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { MINI_PARA_MAX_CHAR } from 'freshservice/constants/tickets/common';
import { selectChoose } from 'ember-power-select/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import FreddyEditorCopilot from 'freshservice/tests/pages/components/app-components/freddy/editor-copilot';
import { subscribeService } from 'freshservice/tests/integration/helpers/freddy/editor-copilot/writing-assistant';
import { addRtsMessageEndpoint, MOCK_EXPANDED_TEXT_MESSAGE_RESPONSE } from 'freshservice/tests/integration/helpers/freddy/editor-copilot/index';

const PAGE = create({
	countText   	: text('[data-test-id=count]'),
	isCountVisible	: isVisible('[data-test-id=count]')
});
const freddyEditorCopilot = create(FreddyEditorCopilot);
const CONTENT = 'Test Data';
const EXPECTED_TEXT = `${CONTENT.length} / ${MINI_PARA_MAX_CHAR}`;
const STUB_ACCOUNT = {
	id: 1,
	isWritingAssistantEnabled: true,
};
const STUB_USER = {
	userId: 1,
	privileges: ['ai_writing_assistant'],
};

module(
	'Integration | Component | form-fields/textarea-field',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			const writingAssistantRTSService = this.owner.lookup(
				'service:sockets.writing-assistant-freddy-rts'
			);
			setProperties(this, {
				object: {
					test_para: CONTENT,
				},
				propertyName: 'test_para',
				writingAssistantRTSService
			});
		});
		
		hooks.after(function () {
			this.owner.destroy('service:sockets.writing-assistant-freddy-rts');
		});

		async function renderComponent() {
			await render(hbs`
		<FormFields::TextareaField
			@object			=	{{this.object}}
			@schema			=	{{this.schema}}
			@propertyName	=	{{this.propertyName}}
			@fieldOptions = {{this.fieldOptions}}
		/>
`);
		}

		test('Should show character count for mini paragraphs', async function (assert) {
			this.set('schema', {
				isMiniPara: true,
				maxChar: MINI_PARA_MAX_CHAR,
			});
			await renderComponent();

			assert.equal(
				PAGE.countText,
				EXPECTED_TEXT,
				'count text visible for mini para with expected content'
			);

			this.set('schema', 'isMiniPara', false);

			assert.notOk(PAGE.isCountVisible, 'count text hidden for regular para');
		});

		test('Should render freddy editor copilot footer', async function (assert) {
			stubCurrentAccount(STUB_ACCOUNT);
			stubCurrentUser(STUB_USER);
			let workspace = this.server.create('workspace');
			setProperties(this, {
				fieldOptions: {
					freddyCopilotOptions: ['writing-assistant'],
					workspaceId: workspace.id,
				},
			});

			await renderComponent();
			assert.ok(
				freddyEditorCopilot.editorCopilotFooter.isVisible,
				'Freddy editor copilot footer is visible user has Ai writing assitant privilege'
			);
			STUB_ACCOUNT.skipFreddyAddonCheck = true;
			STUB_USER.privileges = [];
			stubCurrentAccount(STUB_ACCOUNT);
			stubCurrentUser(STUB_USER);
			setProperties(this, {
				fieldOptions: {
					freddyCopilotOptions: ['writing-assistant'],
				},
			});

			await renderComponent();
			assert.ok(
				freddyEditorCopilot.editorCopilotFooter.isVisible,
				'Freddy editor copilot footer is visible user has skipFreddyAddonCheck feature'
			);
		});

		test('Writing Assistant works', async function (assert) {
			subscribeService(this.writingAssistantRTSService)
			addRtsMessageEndpoint.call(this);
			stubCurrentAccount(STUB_ACCOUNT);
			stubCurrentUser(STUB_USER);
			let workspace = this.server.create('workspace');
			setProperties(this, {
				fieldOptions: {
					freddyCopilotOptions: ['writing-assistant'],
					workspaceId: workspace.id,
				},
			});

			await renderComponent();
			await freddyEditorCopilot.editorCopilotFooter.freddyWritingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			// Selecting option as "Expand Text"
			await selectChoose(
				'.writing-assistant-dropdown',
				'.ember-power-select-option',
				0
			);
			let textarea = find('textarea');
			assert.strictEqual(document.activeElement, textarea, 'Editor has focus after operations');
			const message = MOCK_EXPANDED_TEXT_MESSAGE_RESPONSE.message;
      const parsedMessage = JSON.parse(message);
			assert.equal(freddyEditorCopilot.editorCopilot.textareaField.value, parsedMessage.generated_text, 'Expanded text operation has been performed');
		});
	}
);

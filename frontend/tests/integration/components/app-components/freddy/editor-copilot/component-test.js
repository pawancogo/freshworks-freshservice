import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import { setProperties } from '@ember/object';
import { render } from '@ember/test-helpers';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { selectChoose } from 'ember-power-select/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import FreddyEditorCopilot from 'freshservice/tests/pages/components/app-components/freddy/editor-copilot';
import { subscribeService } from 'freshservice/tests/integration/helpers/freddy/editor-copilot/writing-assistant';
import {
	addRtsMessageEndpoint,
	MOCK_EXPANDED_TEXT_MESSAGE_RESPONSE,
} from 'freshservice/tests/integration/helpers/freddy/editor-copilot/index';

const freddyEditorCopilot = create(FreddyEditorCopilot);

const STUB_ACCOUNT = {
	id: 1,
	isWritingAssistantEnabled: true,
};
const CONTENT = 'Test Data';
const STUB_USER = {
	userId: 1,
	privileges: ['ai_writing_assistant'],
};

module(
	'Integration | Component | app-components | freddy | editor-copilot',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount(STUB_ACCOUNT);
			stubCurrentUser(STUB_USER);
			let sinon = getSinonContext();
			const writingAssistantRTSService = this.owner.lookup(
				'service:sockets.writing-assistant-freddy-rts'
			);
			this.store = this.owner.lookup('service:store');
			const workspaces = await this.store.findAll('workspace');
			let currentAccount = this.owner.lookup('service:current-account');
			let currentUser = this.owner.lookup('service:current-user');
			currentAccount.set('language', 'en');
			currentAccount.set('secondaryLanguages', ['fr', 'zh-CN', 'nl']);
			currentUser.set('language', 'th');
			setProperties(this, {
				object: {
					test_description: CONTENT,
				},
				propertyName: 'test_description',
				writingAssistantRTSService,
				fieldOptions: {
					freddyCopilotOptions: ['writing-assistant'],
					workspaceId: workspaces.firstObject.id,
				},
				setHasEditorCopilot: sinon.spy(),
				editor: null,
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:current-user');
			this.owner.destroy('service:current-account');
			this.owner.destroy('service:sockets.writing-assistant-freddy-rts');
		});

		async function renderEditor() {
			await render(hbs`
			<textarea id="editor"></textarea>
`);
		}

		async function renderComponent() {
			await render(hbs`
			{{!-- template-lint-disable no-action --}}
      <AppComponents::Freddy::EditorCopilot
				@editor={{this.editor}}
				@editorValue={{get this.object this.propertyName}}
				@coPilotOptions={{this.fieldOptions.freddyCopilotOptions}}
				@setHasEditorCopilot={{action this.setHasEditorCopilot}}
				@disabled={{false}}
				@workspaceId={{this.fieldOptions.workspaceId}}
			/>
`);
		}

		test('it renders editor copilot', async function (assert) {
			await renderEditor();
			this.editor = document.getElementById('editor');
			await renderComponent();

			assert.ok(
				freddyEditorCopilot.editorCopilotFooter.isVisible,
				'Freddy editor copilot footer is visible'
			);
			assert.ok(
				freddyEditorCopilot.editorCopilotFooter.freddyWritingAssistant
					.writingAssistantContainer.isVisible,
				'Writing assistant is visible'
			);
			assert.ok(
				freddyEditorCopilot.editorCopilotFooter.languageSelectionDropdown
					.isVisible,
				'Language selection dropdown is visible'
			);
		});

		test('it selects the language and perform writing assistant operation', async function (assert) {
			subscribeService(this.writingAssistantRTSService);
			addRtsMessageEndpoint.call(this);
			await renderEditor();
			this.editor = document.getElementById('editor');
			let languageSelectionDropdown =
				freddyEditorCopilot.editorCopilotFooter.languageSelectionDropdown;
			await renderComponent();
			await languageSelectionDropdown.languageSelectionTrigger.click();

			// Selecting option as "Dutch"
			await selectChoose(
				'.language-selection-dropdown',
				'.ember-power-select-option',
				0
			);
			assert.deepEqual(
				languageSelectionDropdown.languageOption.text,
				'ZH-CN',
				'Chinese(ZH-CN) language is selected'
			);
			await freddyEditorCopilot.editorCopilotFooter.freddyWritingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
			// Selecting option as "Expand Text"
			await selectChoose(
				'.writing-assistant-dropdown',
				'.ember-power-select-option',
				0
			);
			const message = MOCK_EXPANDED_TEXT_MESSAGE_RESPONSE.message;
			const parsedMessage = JSON.parse(message);
			assert.equal(
				this.editor.value,
				parsedMessage.generated_text,
				'Expanded text operation has been performed'
			);
		});
	}
);

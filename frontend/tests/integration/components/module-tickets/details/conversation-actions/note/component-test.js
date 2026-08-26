import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Conversation from 'freshservice/tests/pages/components/module-tickets/conversation';
import AtMentionPage, { selectTemplate, setupGroupAgent, SELECTORS } from 'freshservice/tests/pages/components/module-tickets/at-mention';
import SolutionsModalPage from 'freshservice/tests/pages/components/app-components/tcpr-common/solution-modal';
import { fillIn } from '@ember/test-helpers';

import { hbs } from 'ember-cli-htmlbars';
import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { selectChoose } from 'ember-power-select/test-support';
import { create } from 'ember-cli-page-object';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTributejs } from 'freshservice/tests/lib/test-helpers/setup-tribute';
import { find, render, waitFor, waitUntil, triggerEvent, triggerKeyEvent, settled } from '@ember/test-helpers';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import FreddyEditorCopilot from 'freshservice/tests/pages/components/app-components/freddy/editor-copilot';
import { subscribeService } from 'freshservice/tests/integration/helpers/freddy/editor-copilot/writing-assistant';
import { addRtsMessageEndpoint } from 'freshservice/tests/integration/helpers/freddy/editor-copilot/index'

// TODO: Remove stub and use mirage
const agentSearchStub = (context, options = { sendEmpty: false, sendError: false }) => {
	let results = [
		{ id: 101, details: 'Support Test <sample@freshservice.com>', value: 'Support Test', email: 'sample@freshservice.com' },
		{ id: 102, details: 'Christopher Nolan <christopher.nolan@freshservice.com>', value: 'Christopher Nolan', email: 'christopher.nolan@freshservice.com' },
		{ id: 103, details: 'John Deo <john.deo@freshservice.com>', value: 'John Deo', email: 'john.deo@freshservice.com' }
	];

	if (options?.sendEmpty) {
		results = [];
	}

	if (options?.sendError) {
		// error case
		context.server.get('/search/autocomplete/agents', {}, 500);
	} else {
		context.server.get('/search/autocomplete/agents', () => { return { results } });
	}
}
const STUB_ACCOUNT = {
	id: 1,
	isWritingAssistantEnabled: true,
	language: 'en',
	secondaryLanguages: ['fr', 'zh-CN', 'nl']
};
const STUB_USER = {
	userId: 1,
	privileges: ['ai_writing_assistant'],
	preferences: { shortcuts_enabled: false }
};
const freddyEditorCopilot = create(FreddyEditorCopilot);

module('Integration | Component | module-tickets/details/conversation-actions/note', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);
	setupTributejs(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures("tickets");
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
		stubCurrentUser(PLAY_GOD_USER);

		const mockTicket = await this.store.findRecord('ticket', 375);
		this.set('model', mockTicket);
		this.set('updateActionType', () => { });
		this.set('focusEditor', () => { });
		this.set('cancelAction', () => { });
		this.set('updateConversationList', true);
		let noteModel = this.store.createRecord('conversation', {});
		this.set('convoCreateSuccessCallback', () => { });
		this.set('noteModel', noteModel);
		this.set('uniqueId', this.model.id);
	});

	hooks.after(function() {
		this.owner.destroy('service:sockets.writing-assistant-freddy-rts');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:current-user');
	});

	// Open add note editor
	async function renderNoteEditor() {
		await render(hbs`<ModuleTickets::Details::ConversationActions::Note
          @ticketModel              = {{ this.model }}
          @updateActionType         = {{ this.updateActionType }}
          @cancelAction             = {{ this.cancelAction }}
          @focusEditor	            = {{ this.focusEditor}}
          @convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
          @uniqueId					  = {{this.uniqueId}}
          @noteModel					= {{this.noteModel}} />`);
	}

	skip("change note type from private to public", async function(assert) {
		await renderNoteEditor();
		await FormFields.selectSingle("change-note-type", '1');

		let fieldDetails = await FormFields.getDataForField('change-note-type', true);
		assert.equal(fieldDetails.selected, " Add Public Note ");
	});

	test("should not show change note type dropdown if user does not have reply ticket privilege", async function(assert) {
		let currentUserPrivilege = {
			privileges: ["manage_tickets"]
		};
		stubCurrentUser(currentUserPrivilege);

		await renderNoteEditor();

		assert.notOk(Conversation.editorFields.changeNoteTypeDropdownExists)
	});

	test("should not show public note type dropdown if user is business agent", async function(assert) {
		let conversationService = this.owner.lookup('service:conversation');
		conversationService.restrictBusinessAgentAccess = true;

		let currentUserPrivilege = {
			privileges: ["manage_tickets"],
			scoped_privileges: { 0: ['reply_ticket'] },
			isBusinessAgent: true
		};
		stubCurrentUser(currentUserPrivilege);

		await renderNoteEditor();
		assert.ok(Conversation.editorFields.changeNoteTypeDropdownExists);
		assert.ok(await FormFields.checkIfOptionExists('change-note-type', 't:fs.tickets.conversations.add_private_note:()'));
		assert.notOk(await FormFields.checkIfOptionExists('change-note-type', 't:fs.tickets.conversations.add_public_note:()'));
	});

	skip('should add a private note', async function(assert) {
		await FormFields.autocompleteSelectMultiple("to-field", 'andrea', '0');
		await FormFields.autocompleteSelectMultiple("to-field", 'support', '0');
		await Conversation.codeInsert.clickInsertCode();
		assert.ok(Conversation.codeInsert.modalExists);
		await Conversation.codeInsert.fillCode('<h1>hello world</h1>').submit();
		await Conversation.codeInsert.viewCode();
		assert.ok(Conversation.codeInsert.viewCodeActive);
		await Conversation.codeInsert.viewCode();
		assert.equal(Conversation.codeInsert.insertedCodeCount, 1);
		await Conversation.editorFields.noteSubmit();
	});

	skip('should add a public note', async function(assert) {
		await FormFields.autocompleteSelectMultiple("to-field", 'andrea', '0');
		await FormFields.autocompleteSelectMultiple("to-field", 'support', '0');
		await Conversation.codeInsert.clickInsertCode();
		assert.ok(Conversation.codeInsert.modalExists);
		await Conversation.codeInsert.fillCode('<h1>hello world</h1>').submit();
		await Conversation.codeInsert.viewCode();
		assert.ok(Conversation.codeInsert.viewCodeActive);
		await Conversation.codeInsert.viewCode();
		assert.equal(Conversation.codeInsert.insertedCodeCount, 1);
		await Conversation.editorFields.noteSubmit();
	});

	test('error should be thrown when max limit reached for notify to field', async function(assert) {
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing', 'itsm_at_mention_group'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });

		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		setupGroupAgent.apply(this, [3, 3, { agent_count: 50 }]);
		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@' + this.groupsData[0].name.slice(0, 3));
		let option = AtMentionPage.atMentionMenuGroups[0];
		await option.selectUser();

		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		await waitUntil(function() {
			return find('.conversation-mention-item-spinner') === null
		}, { timeout: 3000 });
		assert.ok(Conversation.editorFields.limitReachedAlert, 'notify-to limit exceeded alert been shown');
	});

	test('should close add note editor on clicking cancel button', async function(assert) {
		await renderNoteEditor();
		await Conversation.editorFields.noteCancel();

		await render(hbs`<ModuleTickets::Details::ConversationActions
            @ticketModel={{this.model}}
            @updateConversationList = {{this.updateConversationList}} @page="ticket" />`);

		assert.ok(Conversation.conversationActionsExists);
		assert.notOk(Conversation.conversationActions.addNoteEditorExists, 'Add note editor shouldnt be shown once cancel is clicked');
	});

	skip('allows edit of collab note', async function(assert) {
		setupFroalaEditor(hooks);
		let noteModel = this.store.createRecord('conversation', {
			source: 8,
			body: `
          <div class="editable-collab-note-content">Initial editable content</div>
          <div class="non-editable-collab-note-content">Non editable content</div>`
		});
		this.set('noteModel', noteModel);
		this.set('model.notesSave', (requestHash) => {
			assert.ok(requestHash.body.includes('Content edited'));
			assert.ok(requestHash.body.includes('Non editable content'));
			return new Promise(() => { })
		});
		await renderNoteEditor();
		await waitFor('.froala-editor-container');

		assert.ok(Conversation.editorFields.noteEditorText.includes('Initial editable content'), 'The editable content was picked up in the editor');
		assert.notOk(Conversation.editorFields.noteEditorText.includes('Non editable content'), 'The non editable content was skipped in the editor');
		await Conversation.editorFields.noteEditorFill('Content edited');
		await Conversation.editorFields.noteEditorSend();

		assert.notOk(noteModel.body.includes('Initial editable content'), 'Initial editabled content was overwritten');
		assert.ok(noteModel.body.includes('Content edited'), 'Editable content was overwritten by fill in');
		assert.ok(noteModel.body.includes('Non editable content'), 'Non editable note body was prepended with overwritten text');
		this.owner.destroy('service:store');
	});

	test('should show @mention dropdown on typing @ in editor', async function(assert) {
		agentSearchStub(this);
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@c')
		assert.ok(AtMentionPage.isDropdownVisible, 'at-mention dropdown should be visible')
	});

	test('on select the user from @mention dropdown, at-mentioned user should be added in the editor', async function(assert) {
		agentSearchStub(this);
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@Support');
		let firstOption = AtMentionPage.atMentionMenuUsers[0];
		await firstOption.selectUser();
		await triggerEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup');
		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 1, 'at-mentioned user should added in editor');
		let atMentionedUser = AtMentionPage.mentionedUsersInEditor[0];
		assert.equal(atMentionedUser.taggedValue, '@Support Test');
		assert.equal(atMentionedUser.userIdDataAttribute, '101');
		assert.equal(atMentionedUser.userEmailDataAttribute, 'sample@freshservice.com');
	});

	test('on select the group from @mention dropdown, at-mentioned group should be added in the editor', async function(assert) {
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing', 'itsm_at_mention_group'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });

		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		setupGroupAgent.apply(this);
		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@' + this.groupsData[0].name.slice(0, 3));
		let option = AtMentionPage.atMentionMenuGroups[0];
		const item = this.groupsData.findBy('id', AtMentionPage.atMentionMenuGroups[0].id);
		assert.expect(item.agent_count + 9);

		assert.equal(AtMentionPage.atMentionMenuGroups[0].text, item.name);
		assert.equal(AtMentionPage.atMentionMenuGroups[0].email, this.intl.t('fs.common.at_mention_members', {
			count: item.agent_count
		}), 'option should match # of members');
		await option.selectUser();
		await settled();

		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		assert.equal(AtMentionPage.mentionedGroupInEditor.length, 1, 'at-mentioned group should added in editor');

		assert.equal(AtMentionPage.noteToFieldValues.length, 1, 'Adding group to notify list');
		assert.equal(AtMentionPage.noteToFieldValues[0].text, `${item.name} (${this.intl.t('fs.common.at_mention_members', { count: item.agent_count })})`);
		let atMentionedUser = AtMentionPage.mentionedGroupInEditor[0];
		assert.equal(atMentionedUser.taggedValue, `@${item.name}`);
		assert.equal(atMentionedUser.groupIdDataAttribute, `${item.id}`);
		assert.equal(atMentionedUser.groupNameDataAttribute, item.name);

		await waitUntil(function() {
			return find('.ember-loader') === null
		}, { timeout: 3000 });
		assert.equal(AtMentionPage.noteToFieldValues.length, this.groupsData[0].agent_count, 'removed group and added agents email');
		for (let i = 0; i < item.agent_count; i++) {
			assert.equal(AtMentionPage.noteToFieldValues[i].text, `${this.memberData[i].name} <${this.memberData[i].email}>`);
		}
	});


	test('on select the group from @mention dropdown, at-mentioned group should be added in the editor and then on clear it should be removed', async function(assert) {
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing', 'itsm_at_mention_group'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderNoteEditor();
		setupGroupAgent.apply(this);

		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@' + this.groupsData[0].name.slice(0, 3));
		let option = AtMentionPage.atMentionMenuGroups[0];
		await option.selectUser();

		await triggerEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keydown');
		assert.equal(AtMentionPage.mentionedGroupInEditor.length, 1, 'at-mentioned group should added in editor');

		assert.equal(AtMentionPage.noteToFieldValues.length, 1, 'Adding group to notify list');
		await AtMentionPage.removeAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT);
		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');

		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 0, 'at-mentioned user should removed in editor');
		assert.equal(AtMentionPage.noteToFieldValues.length, 0, 'no at-mentioned user should preset in to fields');
	});


	test('on select the user from @mention dropdown, at-mentioned user should be added to fields', async function(assert) {
		agentSearchStub(this);
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@Ch');
		let option = AtMentionPage.atMentionMenuUsers[1];
		await option.selectUser();
		await triggerEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup');
		assert.equal(AtMentionPage.noteToFieldValues.length, 1, '1 at-mentioned user should preset in to fields');
		assert.equal(AtMentionPage.noteToFieldValues[0].text, 'Christopher Nolan <christopher.nolan@freshservice.com>', 'at-mention user details added in to fields');
	});

	test('on remove @mention user from editor  should be removed from to fields', async function(assert) {
		agentSearchStub(this);
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@Ch');
		let option = AtMentionPage.atMentionMenuUsers[1];
		await option.selectUser();
		await triggerEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup');

		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 1, 'at-mentioned user should added in editor');
		assert.equal(AtMentionPage.noteToFieldValues.length, 1, ' 1 at-mentioned user should preset in to fields');
		await AtMentionPage.removeAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT);
		await triggerEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup');

		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 0, 'at-mentioned user should removed in editor');
		assert.equal(AtMentionPage.noteToFieldValues.length, 0, 'no at-mentioned user should preset in to fields');
	});

	test('should able to @mention using enterkey', async function(assert) {
		agentSearchStub(this);
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@Ch');
		assert.ok(AtMentionPage.isDropdownVisible, 'at-mention dropdown should be visible')
		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keydown', 'Enter');
		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 1, 'at-mentioned user should added in editor');
		assert.equal(AtMentionPage.noteToFieldValues.length, 1, ' 1 at-mentioned user should preset in to fields');
	});

	test('should close the @mention menu when using esc key', async function(assert) {
		agentSearchStub(this);
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@Ch');
		assert.ok(AtMentionPage.isDropdownVisible, 'at-mention dropdown should be visible');
		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keydown', 'Escape');
		assert.notOk(AtMentionPage.isDropdownVisible, 'at-mention dropdown should not be visible')
	});

	test('should show no search match in case result is empty for @mention', async function(assert) {
		agentSearchStub(this, { sendEmpty: true });
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@Ch');
		assert.ok(AtMentionPage.isDropdownVisible, 'at-mention dropdown should be visible');
		assert.ok(AtMentionPage.atMentionMenuNoMatchVisible, 'at-mention dropdown no match template visible');
	});

	test('should not show no search match incase @mention user search is not empty', async function(assert) {
		agentSearchStub(this);
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@Ch');
		assert.ok(AtMentionPage.isDropdownVisible, 'at-mention dropdown should be visible');
		assert.notOk(AtMentionPage.atMentionMenuNoMatchVisible, 'at-mention dropdown should not have not match template rendered');
		assert.equal(AtMentionPage.atMentionMenuUsers.length, 3, 'at-mention menu should be shown with searched users');
	});

	test('should show flash error message incase @mention user search throws error, and render @mention menu with no result template', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		agentSearchStub(this, { sendError: true });
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@Ch');
		assert.ok(dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'error flash message should be shown');
		assert.ok(AtMentionPage.isDropdownVisible, 'at-mention dropdown should be visible');
		assert.ok(AtMentionPage.atMentionMenuNoMatchVisible, 'at-mention dropdown should have renderd for no match');
	});

	test('Should render freddy editor copilot and perform writing assistant interactions by selecting language', async function(assert) {
		const service = this.owner.lookup(
			'service:sockets.writing-assistant-freddy-rts'
		);
		const CONTENT = 'Test Data'
		let currentUser = this.owner.lookup('service:current-user');
		currentUser.set('language', 'th');

		subscribeService(service)
		addRtsMessageEndpoint.call(this);
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);

		await renderNoteEditor()
		// Add text to reply editor
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, CONTENT);
		assert.ok(
			freddyEditorCopilot.editorCopilotFooter.isVisible,
			'Freddy editor copilot footer is visible'
		);

		await freddyEditorCopilot.editorCopilotFooter.languageSelectionDropdown.languageSelectionTrigger.click();
		// Selecting option as "English"
		await selectChoose(
			'.language-selection-dropdown',
			'.ember-power-select-option',
			0
		);
		assert.deepEqual(
			freddyEditorCopilot.editorCopilotFooter.languageSelectionDropdown
				.languageOption.text,
			'ZH-CN',
			'Chinese (first on list) language is selected'
		);
		await freddyEditorCopilot.editorCopilotFooter.freddyWritingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
		// Selecting option as "Expand Text"
		await selectChoose(
			'.writing-assistant-dropdown',
			'.ember-power-select-option',
			0
		);
		assert.notDeepEqual(this.noteModel.body?.string, CONTENT, 'Writing assistant operatior has been performed');
	});

	test('selectedLanguage is user language when user language is in account list', async function(assert) {
		stubCurrentAccount({
			...STUB_ACCOUNT,
			language: 'fr',
			secondaryLanguages: ['de', 'ar']
		});
		stubCurrentUser(STUB_USER);
		this.owner.lookup('service:current-user').set('language', 'de');

		await renderNoteEditor();
		await waitFor('.language-selection-dropdown');

		const triggerSelected = find('.language-selection-dropdown .ember-power-select-trigger .language-option span');
		assert.strictEqual(triggerSelected?.textContent?.trim(), 'DE', 'User language (DE) should be selected when it is in the account list');
	});

	test('selectedLanguage is account primary when user language is not in account list', async function(assert) {
		stubCurrentAccount({
			...STUB_ACCOUNT,
			language: 'fr',
			secondaryLanguages: ['de', 'ar']
		});
		stubCurrentUser(STUB_USER);
		this.owner.lookup('service:current-user').set('language', 'th');

		await renderNoteEditor();
		await waitFor('.language-selection-dropdown');

		const triggerSelected = find('.language-selection-dropdown .ember-power-select-trigger .language-option span');
		assert.strictEqual(triggerSelected?.textContent?.trim(), 'FR', 'Account primary (FR) should be selected when user language is not in the account list');
	});

	test('@mentiion removing group should not remove users if they are added specifically', async function(assert) {
		stubCurrentAccount({ preferences: { shortcuts_enabled: false }, temp_features: ['itsm_at_mention_group'] });
		await renderNoteEditor();
		setupGroupAgent.apply(this);
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		const editor = document.querySelector(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT)
		let text;

		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@' + this.memberData[0].name.slice(0, 2));
		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		let option = AtMentionPage.atMentionMenuUsers[0];
		let memberItem = this.memberData.findBy('id', option.id);
		assert.equal(option.text, memberItem.name);
		await option.selectUser();
		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 1, 'at-mentioned user should added in editor');

		const oneGroupAndMember = [this.memberData[0], { ...this.groupsData[0], isGroup: true, agentCount: this.groupsData[0].agent_count }];
		text = oneGroupAndMember.map(item => selectTemplate(item)).join(' ');
		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, {
			...this.groupsData[0],
			isGroup: true,
			agentCount: this.groupsData[0].agent_count,
			showLoader: true
		});
		await fillIn(editor, text);
		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');

		await waitUntil(function() {
			return find('.conversation-mention-item-spinner') === null
		}, { timeout: 3000 });

		assert.equal(AtMentionPage.noteToFieldValues.length, this.groupsData[0].agent_count, 'at-mentioned user should added in editor');
		await AtMentionPage.removeAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT);

		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		assert.equal(AtMentionPage.noteToFieldValues.length, 1);
		await fillIn(editor, '');
		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		assert.equal(AtMentionPage.noteToFieldValues.length, 0);

		const multipleGroupAndMember = [
			this.memberData[0],
			{ ...this.groupsData[0], showLoader: true, isGroup: true, agentCount: this.groupsData[0].agent_count },
			{ ...this.groupsData[1], showLoader: true, isGroup: true, agentCount: this.groupsData[1].agent_count }
		];
		text = multipleGroupAndMember.map(item => selectTemplate(item)).join(' ')
		await fillIn(editor, text);

		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, this.memberData[0]);
		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, multipleGroupAndMember[1]);
		await waitUntil(() => {
			return find('.conversation-mention-item-spinner') === null
		}, { timeout: 3000 });
		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, multipleGroupAndMember[2]);
		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');

		let maxMembers = Math.max(...multipleGroupAndMember.map(i => i.agentCount || 0));

		await waitUntil(() => {
			return find('.conversation-mention-item-spinner') === null
		}, { timeout: 3000 });
		assert.equal(AtMentionPage.noteToFieldValues.length, maxMembers);
		// Removing 1 / 2 group
		await AtMentionPage.removeAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT);
		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		maxMembers = Math.max(...multipleGroupAndMember.slice(0, -1).map(i => i.agentCount || 0))
		assert.equal(AtMentionPage.noteToFieldValues.length, maxMembers);

		// Removing 2 / 2 group
		await AtMentionPage.removeAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT);
		await triggerKeyEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');

		assert.equal(AtMentionPage.noteToFieldValues.length, 1);
	})

	test('clicking clear button should clear cc/bcc field value and hide cc/bcc field', async function(assert) {

		await renderNoteEditor();

		await Conversation.editorFields.openToField();
		await FormFields.autocompleteSelectMultiple("to-field", 'admin', '0');
		await Conversation.editorFields.clearToField();
		assert.equal(Conversation.editorFields.hasToValue, 0, 'to field values should be cleared');
	});
	test('able to @mention when note editor with agent added to notify list', async function(assert) {
		const mockTicket = await this.store.findRecord('ticket', 4057);
		this.set('model', mockTicket);
		agentSearchStub(this);
		stubCurrentAccount({ temp_features: ['agent_ticket_sharing'] });
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderNoteEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		assert.equal(Conversation.editorFields.toFieldsCount, 1, 'by default agent added to notify list if it is other than current user');
		await AtMentionPage.triggerAtMention(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, '@Ch');
		let option = AtMentionPage.atMentionMenuUsers[1];
		await option.selectUser();
		await triggerEvent(SELECTORS.NOTE.FROALA_EDITIOR_FR_ELEMENT, 'keyup');
		assert.equal(AtMentionPage.noteToFieldValues.length, 2, '1 at-mentioned user should preset in to fields');
		assert.equal(AtMentionPage.noteToFieldValues[1].text, 'Christopher Nolan <christopher.nolan@freshservice.com>', 'at-mention user details added in to fields');
	});

	module('Solutions Quick Preview', function() {
		test('should enable solutions quick preview when mee_solutions_preview temp feature is enabled', async function(assert) {
			stubCurrentAccount({
				temp_features: ['mee_solutions_preview']
			});

			await renderNoteEditor();

			// Open solutions modal
			await Conversation.editorFields.addSolutionArticle();

			// Wait for modal to appear
			await waitFor('[data-test-id="insert-solution-modal"]');

			assert.ok(SolutionsModalPage.modal.hasQuickPreviewClass, 'Modal should have quick-preview-modal class when temp feature is enabled');
		});

		test('should disable solutions quick preview when mee_solutions_preview temp feature is not enabled', async function(assert) {
			stubCurrentAccount({
				temp_features: []
			});

			await renderNoteEditor();

			// Open solutions modal
			await Conversation.editorFields.addSolutionArticle();

			// Wait for modal to appear
			await waitFor('[data-test-id="insert-solution-modal"]');

			assert.notOk(SolutionsModalPage.modal.hasQuickPreviewClass, 'Modal should not have quick-preview-modal class when temp feature is not enabled');
		});
	});
});

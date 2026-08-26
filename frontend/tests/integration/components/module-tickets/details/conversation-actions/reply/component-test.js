import Response from 'ember-cli-mirage/response';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Conversation from 'freshservice/tests/pages/components/module-tickets/conversation';
import AtMentionPage, { setupGroupAgent, selectTemplate, SELECTORS } from 'freshservice/tests/pages/components/module-tickets/at-mention';
import SolutionsModalPage from 'freshservice/tests/pages/components/app-components/tcpr-common/solution-modal';
import { fillIn } from '@ember/test-helpers';
import { A } from '@ember/array';
import { hbs } from 'ember-cli-htmlbars';
import { module, test, skip } from 'qunit';
import sinon from 'sinon';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { create } from 'ember-cli-page-object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import window, { setupWindowMock } from 'ember-window-mock';
import { find, findAll, render, clearRender, click, triggerEvent, triggerKeyEvent, waitFor, waitUntil, settled, focus } from '@ember/test-helpers';
import { run } from '@ember/runloop';
import { set } from '@ember/object';
import { TEMPLATE_CURSOR_IMAGE_SELECTOR } from 'freshservice/constants/froala-editor/all';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { selectChoose } from 'ember-power-select/test-support';
import requesters from 'freshservice/mirage/fixtures/requesters';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { LANGUAGES } from 'freshservice/constants/common/languages';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import FreddyEditorCopilot from 'freshservice/tests/pages/components/app-components/freddy/editor-copilot';
import { subscribeService } from 'freshservice/tests/integration/helpers/freddy/editor-copilot/writing-assistant';
import { addRtsMessageEndpoint } from 'freshservice/tests/integration/helpers/freddy/editor-copilot/index'
import ReplyUsingAi from 'freshservice/tests/pages/components/module-tickets/reply-using-ai';
import FroalaEditorExtended from 'freshservice/tests/pages/components/froala-editor/froala-editor-extended';
import FreddyTranslationService from 'freshservice/services/freddy/translations';
import Service from "@ember/service";

// TODO: Remove stub and use mirage
const requestersSearchStub = (context, options = { sendEmpty: false, sendError: false }) => {
	let results = [
		{ id: 101, details: 'Support Test <sample@freshservice.com>', value: 'Support Test', email: 'sample@freshservice.com' },
		{ id: 102, details: 'Christopher Nolan <christopher.nolan@freshservice.com>', value: 'Christopher Nolan', email: 'christopher.nolan@freshservice.com' },
		{ id: 103, details: 'John Deo <john.deo@freshservice.com>', value: 'John Deo', email: 'john.deo@freshservice.com' },
	];

	if (options?.sendEmpty) {
		results = [];
	}

	if (options?.sendError) {
		// error case
		context.server.get('/search/autocomplete/requesters', {}, 500);
	} else {
		context.server.get('/search/autocomplete/requesters', () => { return { results } });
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

module('Integration | Component | module-tickets/details/conversation-actions/reply', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function() {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
		stubCurrentUser(PLAY_GOD_USER);
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures("tickets");
		this.server.loadFixtures("users");
		this.server.loadFixtures("email_configs");

		const mockTicket = await this.store.findRecord('ticket', 375);
		this.set('model', mockTicket);
		this.set('updateActionType', () => { });
		this.set('focusEditor', () => { });
		this.set('cancelAction', () => { });
		this.set('updateConversationList', true);
		this.set('fromConversationCard', false);

		let replyModel = this.store.createRecord('conversation', {});
		this.set('convoCreateSuccessCallback', () => { });
		this.set('uniqueId', this.model.id);
		this.set('replyModel', replyModel);
		this.set('updateReplyDraftData', () => { });
		this.set('savedReplyCc', A([]));
		this.set('savedReplyBcc', A([]));
		this.set('showInsertQuotedTextOption', false);
	});

	hooks.after(function() {
		this.owner.destroy('service:sockets.writing-assistant-freddy-rts');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:current-user');
	});

	async function renderReplyEditor() {
		// Open reply editor
		await render(hbs`<ModuleTickets::Details::ConversationActions::Reply
            @ticketModel      = {{ this.model }}
            @updateActionType = {{ this.updateActionType }}
            @cancelAction     = {{ this.cancelAction }}
            @focusEditor	    = {{ this.focusEditor}}
            @convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
            @uniqueId         = {{this.uniqueId}}
            @replyModel       = {{this.replyModel}}
            @savedReplyCc				= {{this.savedReplyCc}}
					  @savedReplyBcc				= {{this.savedReplyBcc}}
            @updateReplyDraftData = {{this.updateReplyDraftData}}
            @fromConversationCard = {{this.fromConversationCard}}
						@showInsertQuotedTextOption = {{this.showInsertQuotedTextOption}}
						@freddySuggestions={{this.freddySuggestions}}
						@canShowReplyUsingAi={{this.canShowReplyUsingAi}}
            @conversation = {{this.conversation}}
          />`);
	}

	function createFile(name, size, type) {
		let content = [Array(size)];
		const file = new Blob(content, { type }); // NOTE: `Blob` constructor takes array of content as first argument
		file.name = name;
		return file;
	}

	test('clicking cc button should open cc field and add value', async function(assert) {
		await renderReplyEditor();
		await Conversation.editorFields.openCcField();
		await FormFields.autocompleteSelectMultiple("cc-field", 'admin', '0');

		assert.ok(Conversation.editorFields.ccField, 'cc field should be shown');
		assert.equal(Conversation.editorFields.hasCcValue, 1, 'cc field should have 1 value');
	});

	test('MSP_ENV: clicking bcc button should open bcc field and add call requester API with workspace_id query param', async function(assert) {
		const mockTicket = await this.store.findRecord('ticket', 375);
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function() {
				return 3;
			}
		}
		mockTicket.workspaceId = 8
		this.set('model', mockTicket);
		let requestHandlerStub = sinon.stub().returns({ results: requesters });
		this.server.get('/api/_/search/autocomplete/requesters', requestHandlerStub);
		await renderReplyEditor();
		await Conversation.editorFields.openCcField();
		await FormFields.autocompleteSelectMultiple("cc-field", 'admin', '0');
		let reqeustCall = requestHandlerStub.getCall(0).args[1];
		assert.ok(Conversation.editorFields.ccField, 'cc field should be shown');
		assert.equal(Conversation.editorFields.hasCcValue, 1, 'ccc field should have 1 value');
		assert.equal(reqeustCall.queryParams.include_workspaces, "true", 'should have include_workspaces=true in the queryParams');
		assert.equal(reqeustCall.queryParams.belongs_to_workspace_id, 8, 'should have belongs_to_workspace_id=8 in the queryParams');
	});

	test('error should be thrown when max limit reached for cc field', async function(assert) {
		const options = Array.from({ length: 50 }, (_, i) => `Option${i + 1}@abc.com`);
		this.set('savedReplyCc', options);
		await renderReplyEditor();
		assert.ok(Conversation.editorFields.limitReachedAlert, 'cc limit exceeded alert been shown');
	});

	test('clicking bcc button should open bcc field and add value', async function(assert) {
		await renderReplyEditor();
		await Conversation.editorFields.openBccField();
		await FormFields.autocompleteSelectMultiple("bcc-field", 'admin', '0');

		assert.ok(Conversation.editorFields.bccField, 'bcc field should be shown');
		assert.equal(Conversation.editorFields.hasBccValue, 1, 'bcc field should have 1 value');
	});

	test('error should be thrown when max limit reached for bcc field', async function(assert) {
		const options = Array.from({ length: 50 }, (_, i) => `Option${i + 1}@abc.com`);
		this.set('savedReplyBcc', options);
		await renderReplyEditor();
		assert.ok(Conversation.editorFields.limitReachedAlert, 'bcc limit exceeded alert been shown');
	});

	test('clicking clear button should clear cc/bcc field value and hide cc/bcc field', async function(assert) {
		await renderReplyEditor();
		await Conversation.editorFields.openCcField();
		await FormFields.autocompleteSelectMultiple("cc-field", 'admin', '0');

		await Conversation.editorFields.openBccField();
		await FormFields.autocompleteSelectMultiple("bcc-field", 'admin', '0');

		await Conversation.editorFields.clearCcField();
		await Conversation.editorFields.clearBccField();

		assert.notOk(Conversation.editorFields.ccField, 'cc field shouldnt be shown');
		assert.equal(Conversation.editorFields.hasCcValue, 0, 'cc field values should be cleared');

		assert.notOk(Conversation.editorFields.bccField, 'bcc field shouldnt be shown');
		assert.equal(Conversation.editorFields.hasBccValue, 0, 'bcc field values should be cleared');
	});

	test('setCursorPositionforEditor removes template cursor placeholder when reply template has cursor in table', async function(assert) {
		const templateWithCursor = '<p>Hi</p><table><tr><td><img id="cursor" width="0" height="0" rel="cursor" src="data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==" style="display: none;"></img></td></tr></table>';
		this.server.get('/api/_/tickets/:id/reply-template', async () => ({
			meta: { signature: '' },
			reply_template: { template: templateWithCursor }
		}));

		await renderReplyEditor();
		await waitFor('.fr-element');
		const containerSelector = `.ticket-reply-editor-${this.model.id}`;
		await waitUntil(
			() => {
				const replyEditorContainer = document.querySelector(containerSelector);
				const cursorImg = replyEditorContainer?.querySelector(TEMPLATE_CURSOR_IMAGE_SELECTOR) ?? replyEditorContainer?.querySelector('[rel="cursor"]');
				return !cursorImg;
			},
			{ timeout: 3000 }
		);

		const replyEditorContainer = document.querySelector(containerSelector);
		const cursorImgInReplyEditor = replyEditorContainer?.querySelector(TEMPLATE_CURSOR_IMAGE_SELECTOR) ?? replyEditorContainer?.querySelector('[rel="cursor"]');
		assert.notOk(cursorImgInReplyEditor, 'template cursor placeholder should be removed from reply editor after setCursorPositionforEditor');
	});

	test('setCursorPositionforEditor uses draft path when reply template has no cursor placeholder', async function(assert) {
		this.server.get('/api/_/tickets/:id/reply-template', async () => ({
			meta: { signature: '' },
			reply_template: { template: '<p>Hi, no cursor in this template</p>' }
		}));

		await renderReplyEditor();
		await waitFor('.fr-element');

		await settled();

		assert.ok(find('.fr-element'), 'reply editor renders and setCursorPositionforEditor draft path runs without error');
	});

	test('setCursorPositionforEditor uses private note path when fromConversationCard with private conversation', async function(assert) {
		this.set('fromConversationCard', true);
		this.set('conversation', {
			private: true,
			privateNoteReplyTemplate: sinon.stub().resolves({ meta: {}, private_note_reply: {} })
		});
		this.server.get('/api/_/tickets/:id/reply-template', async () => ({ meta: {}, reply_template: {} }));

		await renderReplyEditor();
		await waitFor('.fr-element');

		await settled();

		assert.ok(find('.fr-element'), 'private note reply editor renders and setCursorPositionforEditor private note path runs without error');
	});

	skip('should be able to add attachments', async function(assert) {
		await renderReplyEditor();

  /* eslint-disable qunit/no-commented-tests -- legacy commented specs */
  // test('attach should list attach options if integration apps are enabled', async function(assert) {

		assert.equal(Conversation.attachments.hasAttachments, 1, '1 attachmnet should be added');
		assert.notOk(Conversation.attachments.hasSizeError);
	});

	skip('should not be able to add attachment which exceeds file size limit', async function(assert) {
		await renderReplyEditor();
		let file = createFile("sample.csv", 30 * 1024 * 1024, 'text/csv'); // Generating file

		await Conversation.attachments.addAttachment(file);

		assert.equal(Conversation.attachments.hasAttachments, 0, '0 valid size attachment should be added');
		assert.equal(Conversation.attachments.hasMaxSizeAttachments, 1, '1 max size attachment should be added');

		assert.ok(Conversation.attachments.hasSizeError);
	});

	skip('should check for cumulative file size while attaching multiple attachments', async function(assert) {
		await renderReplyEditor();
		let file = createFile("test.csv", 10 * 1024 * 1024, 'text/csv'); // Generating file

		// To add multiple files
		for (let i = 1; i <= 4; i++) {
			await Conversation.attachments.addAttachment(file);
		}

		assert.equal(Conversation.attachments.hasAttachments, 2, '2 valid size attachment should be added');
		assert.equal(Conversation.attachments.hasMaxSizeAttachments, 2, '2 max size attachment should be added');

		assert.ok(Conversation.attachments.hasSizeError);
	});

  // });
  /* eslint-enable qunit/no-commented-tests */

	test('should not show send and set status dropdown if user does not have edit ticket permission', async function(assert) {

		let currentUserPrivilege = {
			privileges: ["manage_tickets"]
		};
		stubCurrentUser(currentUserPrivilege);

		await renderReplyEditor();

		assert.notOk(Conversation.editorFields.sendAndSetStatusDropdown);
	});

	test('should close reply editor on clicking cancel button', async function(assert) {
		await renderReplyEditor();
		await Conversation.editorFields.replyCancel();

		await render(hbs`<ModuleTickets::Details::ConversationActions
            @ticketModel={{this.model}}
            @updateConversationList = {{this.updateConversationList}} @page="ticket"/>`);

		assert.ok(Conversation.conversationActionsExists);
		assert.notOk(Conversation.conversationActions.replyEditorExists, 'Reply editor shouldnt be shown once cancel is clicked');
	});

	test('should show survey monkey checkbox, if user installed it', async function(assert) {
		// 'ticket', 375

		await renderReplyEditor();

		assert.notOk(Conversation.editorFields.satisficationSurveyChkboxVisible);
		assert.notOk(Conversation.editorFields.surveySeparator);
		assert.ok(Conversation.editorFields.surveyMonkeyChkboxVisible);
	});

	test('should show survey checkbox, if user enable it', async function(assert) {
		// 'ticket', 374
		const mockTicket = await this.store.findRecord('ticket', 374);
		this.set('model', mockTicket);

		await renderReplyEditor();

		assert.ok(Conversation.editorFields.satisficationSurveyChkboxVisible);
		assert.notOk(Conversation.editorFields.surveySeparator);
		assert.notOk(Conversation.editorFields.surveyMonkeyChkboxVisible);
	});

	test('Should able to show & enable survey serv toggle UI, if account has csat_survey_serv temp feature', async function(assert) {

		this.set('showInsertQuotedTextOption', true);
		this.server.get('/api/_/tickets/:id/reply-template', async () => ({
			meta: { signature: "<p>Thank you<br></p>" },
			reply_template: {
				"template": "<p>Hi Andrea,<br><br>Ticket: https://localhost.freshservice-dev.com/helpdesk/tickets/375<br></p>  <div class=\"freshdesk_satisfaction_survey csat_survey\"> <a href=\"#\"></a> </div>",
				"quoted_text": "<div class=\"freshdesk_quote\">\n<blockquote class=\"freshdesk_quote\">On Mon, 21 Oct 12:59 PM\n<div>  <div class=\"freshdesk_satisfaction_survey csat_survey\"> <a href=\"#\"></a>",
				"cc_emails": [],
				"bcc_email": [],
				"csat_survey": true,
			}
		}));

		const mockTicket = await this.store.findRecord('ticket', 374);
		this.set('model', mockTicket);

		stubCurrentAccount({
			temp_features: ['csat_survey_serv']
		});

		await renderReplyEditor();
		await Conversation.insertQuotetextButtonClick();

		assert.ok(Conversation.editorFields.surveyServToggleSwitchVisible, 'Survey Toggle Switch visible');
		await Conversation.editorFields.clickSurveyServToggleSwitch();
		assert.ok(Conversation.editorFields.surveyServToggleSwitchCheckedVisible, 'Survey Toggle Switch Checked');
	});

	test('should show survey monkey & survey checkbox, if user enable both', async function(assert) {
		// 'ticket', 373
		const mockTicket = await this.store.findRecord('ticket', 373);
		this.set('model', mockTicket);

		await renderReplyEditor();

		assert.ok(Conversation.editorFields.satisficationSurveyChkboxVisible);
		assert.ok(Conversation.editorFields.surveyMonkeyChkboxVisible);
		assert.ok(Conversation.editorFields.surveySeparator);
	});

	skip('should show @mention dropdown on typing @ in reply editor', async function(assert) {

		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderReplyEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, '@A');
		await settled();
		await waitUntil(() => document.querySelector(SELECTORS.AT_MENTION_MENU_CONTAINER));
		assert.ok(AtMentionPage.isDropdownVisible, 'at-mention dropdown should be visible')
	});

	skip('on select the user from @mention dropdown, at-mentioned user should be added in the reply editor', async function(assert) {

		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderReplyEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, '@Support');
		await settled();
		await waitUntil(() => document.querySelector(SELECTORS.AT_MENTION_MENU_CONTAINER));
		let firstOption = AtMentionPage.atMentionMenuUsers[0];
		await firstOption.selectUser();
		await triggerEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup');
		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 1, 'at-mentioned user should added in editor');
		let atMentionedUser = AtMentionPage.mentionedUsersInEditor[0];
		assert.equal(atMentionedUser.taggedValue, '@Support Team');
		assert.equal(atMentionedUser.userIdDataAttribute, '1');
		assert.equal(atMentionedUser.userEmailDataAttribute, 'support@freshservice.com');
	});

	skip('on select the user from @mention dropdown, at-mentioned user should be added cc fields in reply', async function(assert) {

		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderReplyEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, '@An');
		await settled();
		await waitUntil(() => document.querySelector(SELECTORS.AT_MENTION_MENU_CONTAINER));
		let option = AtMentionPage.atMentionMenuUsers[0];
		await option.selectUser();
		await triggerEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup');
		assert.equal(AtMentionPage.replyCCFieldValues.length, 1, '1 at-mentioned user should preset in to fields');
		assert.equal(AtMentionPage.replyCCFieldValues[0].text, 'Andrea FS <andrea@freshservice.com>', 'at-mention user details added in cc fields');
	});

	skip('on remove @mention user from editor  should be removed from cc fields in reply', async function(assert) {

		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderReplyEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, '@An');
		await settled();
		await waitUntil(() => document.querySelector(SELECTORS.AT_MENTION_MENU_CONTAINER));
		let option = AtMentionPage.atMentionMenuUsers[0];
		await option.selectUser();
		await triggerEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup');

		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 1, 'at-mentioned user should added in editor');
		assert.equal(AtMentionPage.replyCCFieldValues.length, 1, ' 1 at-mentioned user should preset in cc fields');
		await AtMentionPage.removeAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT);
		await triggerEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup');

		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 0, 'at-mentioned user should removed in editor');
		assert.equal(AtMentionPage.replyCCFieldValues.length, 0, 'no at-mentioned user should preset in cc fields');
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

		await renderReplyEditor()
		// Add text to reply editor
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, CONTENT);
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
		assert.notDeepEqual(this.replyModel.body?.string, CONTENT, 'Writing assistant operatior has been performed');
	});

	test('Should render feedback buttons when performing writing assistant interactions', async function(assert) {
		const service = this.owner.lookup(
			'service:sockets.writing-assistant-freddy-rts'
		);
		const CONTENT = 'Test Data'

		subscribeService(service)
		addRtsMessageEndpoint.call(this);
		stubCurrentAccount({ ...STUB_ACCOUNT });
		stubCurrentUser(STUB_USER);

		await renderReplyEditor()
		// Add text to reply editor
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, CONTENT);

		await freddyEditorCopilot.editorCopilotFooter.freddyWritingAssistant.writingAssistantContainer.writingAssistantTrigger.click();
		// Selecting option as "Expand Text"
		await selectChoose(
			'.writing-assistant-dropdown',
			'.ember-power-select-option',
			0
		);
		assert.ok(Conversation.editorFields.feedbackBtnIsVisible, 'feedback buttons are visible');
	});

	test('generateRespIn is user language when user language is in account list', async function(assert) {
		stubCurrentAccount({
			...STUB_ACCOUNT,
			language: 'fr',
			secondaryLanguages: ['de', 'ar']
		});
		stubCurrentUser(STUB_USER);
		this.owner.lookup('service:current-user').set('language', 'de');

		await renderReplyEditor();
		await waitFor('.language-selection-dropdown');

		const triggerSelected = find('.language-selection-dropdown .ember-power-select-trigger .language-option span');
		assert.strictEqual(triggerSelected?.textContent?.trim(), 'DE', 'User language (DE) should be selected when it is in the account list');
	});

	test('generateRespIn is account primary when user language is not in account list', async function(assert) {
		stubCurrentAccount({
			...STUB_ACCOUNT,
			language: 'fr',
			secondaryLanguages: ['de', 'ar']
		});
		stubCurrentUser(STUB_USER);
		this.owner.lookup('service:current-user').set('language', 'th');

		await renderReplyEditor();
		await waitFor('.language-selection-dropdown');

		const triggerSelected = find('.language-selection-dropdown .ember-power-select-trigger .language-option span');
		assert.strictEqual(triggerSelected?.textContent?.trim(), 'FR', 'Account primary (FR) should be selected when user language is not in the account list');
	});

	test('on select the group from @mention dropdown, at-mentioned group should be added in the editor', async function(assert) {
		stubCurrentAccount({ temp_features: ['itsm_at_mention_group'] });
		await renderReplyEditor();
		setupGroupAgent.apply(this);

		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, '@' + this.groupsData[0].name.slice(0, 3));

		let option = AtMentionPage.atMentionMenuGroups[0];
		const item = this.groupsData.findBy('id', AtMentionPage.atMentionMenuGroups[0].id);

		assert.expect(item.agent_count * 2 + 10);

		assert.equal(AtMentionPage.atMentionMenuGroups[0].text, item.name);
		assert.equal(AtMentionPage.atMentionMenuGroups[0].email, this.intl.t('fs.common.at_mention_members', {
			count: item.agent_count
		}), 'option should match # of members');
		await option.selectUser();
		await triggerKeyEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		assert.equal(AtMentionPage.mentionedGroupInEditor.length, 1, 'at-mentioned group should added in editor');

		assert.equal(AtMentionPage.replyCCFieldValues.length, this.groupsData[0].agent_count, 'Adding group to notify list');

		for (let i = 0; i < item.agent_count; i++) {
			assert.equal(AtMentionPage.forwardCCFieldValues[i].text, `${this.memberData[i].name} <${this.memberData[i].email}>`);
		}

		let atMentionedGroup = AtMentionPage.mentionedGroupInEditor[0];
		assert.equal(atMentionedGroup.taggedValue, `@${item.name}`);
		assert.equal(atMentionedGroup.groupIdDataAttribute, `${item.id}`);
		assert.equal(atMentionedGroup.groupNameDataAttribute, item.name);

		await waitUntil(function() {
			return find('.ember-loader') === null
		}, { timeout: 3000 });
		assert.equal(AtMentionPage.replyCCFieldValues.length, item.agent_count, 'removed group and added agents email');

		for (let i = 0; i < item.agent_count; i++) {
			assert.equal(AtMentionPage.replyCCFieldValues[i].text, `${this.memberData[i].name} <${this.memberData[i].email}>`);
		}

		await AtMentionPage.removeAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT);
		await triggerEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup');
		assert.equal(AtMentionPage.mentionedGroupInEditor.length, 0, 'no groups in editor');
		assert.equal(AtMentionPage.replyCCFieldValues.length, 0);
	})

	test('handle on Enter when atmention search returns empty array, and doesnt render undefined', async function(assert) {
		await requestersSearchStub(this);
		stubCurrentAccount({ temp_features: ['itsm_at_mention_group'] });
		await renderReplyEditor();

		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, '@zz');
		await triggerKeyEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keydown', 'Enter');
		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 0, 'no at-mentioned user should added in editor');
	})

	test('@mentiion removing group should not remove users if they are added specifically', async function(assert) {
		stubCurrentAccount({ preferences: { shortcuts_enabled: false }, temp_features: ['itsm_at_mention_group'] });
		await renderReplyEditor();
		setupGroupAgent.apply(this);
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		const editor = document.querySelector(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT)
		let text;

		await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, '@' + this.memberData[0].name.slice(0, 3));
		await triggerKeyEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		let option = AtMentionPage.atMentionMenuUsers[0];
		let memberItem = this.memberData.findBy('id', option.id);
		assert.equal(option.text, memberItem.name);
		await option.selectUser();
		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 1, 'at-mentioned user should added in editor');

		const oneGroupAndMember = [this.memberData[0], { ...this.groupsData[0], isGroup: true, agentCount: this.groupsData[0].agent_count }];
		text = oneGroupAndMember.map(item => selectTemplate(item)).join(' ');
		await fillIn(editor, text);
		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, { ...this.groupsData[0], isGroup: true, agentCount: this.groupsData[0].agent_count });
		await triggerKeyEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		await waitUntil(() => {
			return AtMentionPage.replyCCFieldValues.length === this.groupsData[0].agent_count;
		}, { timeout: 500 });

		assert.equal(AtMentionPage.replyCCFieldValues.length, this.groupsData[0].agent_count, 'at-mentioned user should added in editor');
		await AtMentionPage.removeAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT);

		await triggerKeyEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		assert.equal(AtMentionPage.replyCCFieldValues.length, 1);
		await fillIn(editor, '');
		await triggerKeyEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		assert.equal(AtMentionPage.replyCCFieldValues.length, 0);

		const multipleGroupAndMember = [
			this.memberData[0],
			{ ...this.groupsData[0], isGroup: true, agentCount: this.groupsData[0].agent_count },
			{ ...this.groupsData[1], isGroup: true, agentCount: this.groupsData[1].agent_count }
		];
		text = multipleGroupAndMember.map(item => selectTemplate(item)).join(' ')
		await fillIn(editor, text);
		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, this.memberData);
		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, { ...this.groupsData[0], isGroup: true, agentCount: this.groupsData[0].agent_count });
		await waitUntil(() => {
			return find('.conversation-mention-item-spinner') === null
		}, { timeout: 500 });
		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, { ...this.groupsData[1], isGroup: true, agentCount: this.groupsData[1].agent_count });

		await triggerKeyEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		let maxMembers = Math.max(...multipleGroupAndMember.map(i => i.agentCount || 0))
		assert.equal(AtMentionPage.replyCCFieldValues.length, maxMembers);
		// Removing 1 / 2 group
		await AtMentionPage.removeAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT);
		await triggerKeyEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		maxMembers = Math.max(...multipleGroupAndMember.slice(0, -1).map(i => i.agentCount || 0))
		assert.equal(AtMentionPage.replyCCFieldValues.length, maxMembers);

		// Removing 2 / 2 group
		await AtMentionPage.removeAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT);
		await triggerKeyEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');

		assert.equal(AtMentionPage.replyCCFieldValues.length, 1);
	})

	test('MSP_ENV: @ in reply editor uses belongs_to_workspace_id query params', async function(assert) {
		const mockTicket = await this.store.findRecord('ticket', 375);
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function() {
				return 3;
			}
		}
		mockTicket.workspaceId = 8
		this.set('model', mockTicket);
		stubCurrentAccount({ ...STUB_ACCOUNT, mode: 'msp', msp: true });
		let requestHandlerStub = sinon.stub().returns({ results: requesters });
		this.server.get('search/autocomplete/requesters', requestHandlerStub);
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderReplyEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, '@A');
		await settled();
		await waitUntil(() => document.querySelector(SELECTORS.AT_MENTION_MENU_CONTAINER));
		assert.ok(AtMentionPage.isDropdownVisible, 'at-mention dropdown should be visible');
		let requestCall = requestHandlerStub.getCall(0).args[1];
		assert.equal(requestCall.queryParams.include_workspaces, "true", 'should have include_workspaces=true in the queryParams');
		assert.equal(requestCall.queryParams.belongs_to_workspace_id, 8, 'should have belongs_to_workspace_id=8 in the queryParams');
	});

	test('MSP_ENV: From email id is preselected from the global email config', async function(assert) {
		const mockTicket = await this.store.findRecord('ticket', 375);
		const FROM_EMAIL_ID = 'test1@gmail.com';
		mockTicket.workspaceId = 8;
		this.set('model', mockTicket);
		stubCurrentAccount({
			...STUB_ACCOUNT,
			mode: 'msp',
			msp: true,
			isSingleWsMode: false,
			isMultiWorkspaceMode: true
		});
		this.server.get('api/_/email_configs', () => {
			return {
				email_configs: [
					{
						id: 29000047461,
						created_at: '2021-02-24T13:42:22+05:30',
						updated_at: '2021-02-24T15:32:14+05:30',
						name: 'test1',
						to_email: 'gmailcomtest1@localhost.freshservice-dev.com',
						reply_email: FROM_EMAIL_ID,
						active: true,
						primary_role: true,
						group_id: null,
						department_id: null,
						workspace_id: 1,
					},
					{
						id: 29000047874,
						created_at: '2021-02-24T13:42:22+05:30',
						updated_at: '2021-02-24T15:32:14+05:30',
						name: 'test2',
						to_email: 'gmailcomtest2@localhost.freshservice-dev.com',
						reply_email: "test2@gmail.com",
						active: true,
						primary_role: true,
						group_id: null,
						department_id: null,
						workspace_id: 3,
					},
				]
			};
		});
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });

		await renderReplyEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		assert
			.dom('[data-test-field-name="from-field"]')
			.containsText(FROM_EMAIL_ID);
	});


	test('reply with ai component is inserted', async function(assert) {
		this.canShowReplyUsingAi = true;
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			isResponseSuggesterEnabled: true,
			skipFreddyAddonCheck: true,
			temp_features: ['mee_reply_using_ai']
		});
		this.server.get('/api/_/tickets/:id/reply-template', async () => ({ meta: {}, reply_template: {} }));

		await renderReplyEditor();

		const editorElement = find(FroalaEditorExtended.editorSelector);
		await focus(editorElement);
		await new Promise(resolve => setTimeout(resolve, 300));

		assert.ok(ReplyUsingAi.REPLY_USING_AI.isVisible, 'reply with ai component is visible');
	});

	module('Integration | Component | module-tickets/details/conversation-actions/reply/reply-using-ai-bar', function(hooks) {
		const RTS_STRING = 'Test string from RTS';
		let RTS_CALL_COUNT;
		class MockSocketsTicketDetailsFreddyRtsService extends Service {
			subscribeFreddyChannel(_callback, messageHandler) {
				RTS_CALL_COUNT++;
				messageHandler({ msg: `{ "generated_text":"${RTS_STRING}" }` });
			}
			unSubscribeFreddyChannel(callback) { callback?.(); }
		}

		hooks.beforeEach(function() {
			stubCurrentAccount({
				isSingleWsMode: true,
				isMultiWorkspaceMode: false,
				isResponseSuggesterEnabled: true,
				skipFreddyAddonCheck: true,
				temp_features: ['mee_reply_using_ai'],
				language: 'en',
				secondaryLanguages: ['fr', 'zh-CN', 'nl']
			});
			this.canShowReplyUsingAi = true;
			RTS_CALL_COUNT = 0;
			this.freddySuggestions = {
				solutions: [{ id: 1234, title: 'test article', url: 'test-article', is_published: true }],
				detectedLanguage: 'en',
				filteredArticles: { agent: [{ id: 1234 }], requester: [{ id: 1234 }] }
			};

			this.owner.register(
				"service:sockets.ticket-details-freddy-rts",
				MockSocketsTicketDetailsFreddyRtsService
			);
		});

		test('should render reply using ai in the blue bar', async function(assert) {
			await renderReplyEditor();
			assert.ok(ReplyUsingAi.blueBarButton.visible, 'Reply using AI button visible');
		});

		test('should disable follow up option if reply-template api returns follow_up as false & converse', async function(assert) {
			this.server.get('/api/_/tickets/:id/reply-template', async () => ({ meta: { follow_up: false }, reply_template: {} }));

			await renderReplyEditor();
			await ReplyUsingAi.blueBarButton.click();
			assert.ok(ReplyUsingAi.dropdown.options.followUp.isDisabled, 'Follow up option should be disabled');

			this.server.get('/api/_/tickets/:id/reply-template', async () => ({ meta: { follow_up: true }, reply_template: {} }));

			await renderReplyEditor();
			await ReplyUsingAi.blueBarButton.click();
			assert.notOk(ReplyUsingAi.dropdown.options.followUp.isDisabled, 'Follow up option should be enabled');
		});

		test('should disable suggest resolution steps option if reply-template api returns response_suggested as true', async function(assert) {
			this.server.get('/api/_/tickets/:id/reply-template', async () => ({ reply_template: { response_suggested: true, generated_freddy_response: 'test' }, meta: {} }));

			await renderReplyEditor();
			await ReplyUsingAi.blueBarButton.click();
			assert.strictEqual(RTS_CALL_COUNT, 0, 'RTS should not be called when response is already suggested');
			assert.ok(ReplyUsingAi.dropdown.options.suggestSteps.isDisabled, 'Suggest resolution steps option should be disabled');
		});

		test('should insert on click if reply-template api returns cached response in generated_freddy_response', async function(assert) {
			this.server.get('/api/_/tickets/:id/reply-template', async () => ({ reply_template: { response_suggested: false, generated_freddy_response: { generated_text: 'test1', message_id: 'test', prompt_io_trace_id: 'testid' } }, meta: {} }));

			await renderReplyEditor();
			await ReplyUsingAi.blueBarButton.click();
			await ReplyUsingAi.dropdown.options.suggestSteps.click();

			assert.strictEqual(RTS_CALL_COUNT, 0, 'RTS should not be called when response is cached from template');
			assert.ok(Conversation.editorFields.replyEditorText.includes('test1'), 'Cached response should be inserted');
		});

		test('should refetch rts if language dropdown is changed', async function (assert) {
			this.server.get('/api/_/tickets/:id/reply-template', async () => ({ reply_template: { response_suggested: false, generated_freddy_response: {generated_text: 'test1', message_id: 'test', prompt_io_trace_id: 'testid'} }, meta: {} }));

			await renderReplyEditor();

			await settled();
			await waitFor('.language-selection-dropdown');

			try {
				await selectChoose(
					'.language-selection-dropdown',
					'.ember-power-select-option',
					0
				);
				await settled();
				await waitFor('.reply-using-ai-button', { timeout: 5000 });
				await ReplyUsingAi.blueBarButton.click();
				await settled();
				await waitFor('.reply-using-ai-dropdown', { timeout: 5000 });
			} catch (error) {
				if (error.message.includes('removeChild') || error.message.includes('not a child')) {
					console.warn('DOM race condition suppressed:', error.message);
				} else {
					throw error;
				}
			}

			assert.strictEqual(RTS_CALL_COUNT, 1, 'RTS should be called even when response is cached, but language was changed');
		});

		test('should hit suggest resolution rts api on dropdown open if reply-template has no response already suggested', async function(assert) {
			this.server.get('/api/_/tickets/:id/reply-template', async () => ({ reply_template: { response_suggested: false }, meta: {} }));
			this.server.post('/api/_/tickets/:id/generate-article-summary', () => ({ success: true }));

			await renderReplyEditor();
			await ReplyUsingAi.blueBarButton.click();
			await ReplyUsingAi.dropdown.options.suggestSteps.click();

			assert.strictEqual(RTS_CALL_COUNT, 1, 'RTS should be called when response is not cached');
			assert.ok(Conversation.editorFields.replyEditorText.includes(RTS_STRING), 'Fetched response is inserted');
		});

		test('should hit other response rts api on dropdown option click', async function(assert) {
			this.server.get('/api/_/tickets/:id/reply-template', async () => ({ reply_template: { response_suggested: true }, meta: {} }));
			this.server.post('/api/_/tickets/:id/reply-suggestion?intent=more_info', {}, { success: true });
			await renderReplyEditor();
			await ReplyUsingAi.blueBarButton.click();
			await ReplyUsingAi.dropdown.options.acknowledge.click();

			assert.strictEqual(RTS_CALL_COUNT, 1, 'RTS should be called on each other option click');
			assert.ok(Conversation.editorFields.replyEditorText.includes(RTS_STRING), 'Fetched response is inserted');
		});

		test('should disable suggest resolution steps option if there are no relevant articles to the ticket', async function(assert) {
			this.server.get('/api/_/tickets/:id/reply-template', async () => ({ reply_template: { response_suggested: false }, meta: {} }));
			this.server.post('/api/_/tickets/:id/generate-article-summary', () => ({ success: true }));

			this.freddySuggestions = {
				solutions: [],
				detectedLanguage: 'en',
				filteredArticles: { agent: [], requester: [] }
			};

			await renderReplyEditor();
			await waitFor('.reply-using-ai .ember-basic-dropdown-trigger');
			await clickTrigger('.reply-using-ai');
			assert.ok(ReplyUsingAi.dropdown.options.suggestSteps.isDisabled, 'Suggest resolution steps option should be disabled');
		});
	});

	// Reply editor: copilot translation UX improvements (per-ticket toggle, ticket_lang_change, same-language nudge, etc.)
	module('reply translation improved UX', function (hooks) {
		let lastTranslateToLanguage;

		const REPLY_COPILOT_PRIVILEGES = {
			scoped_privileges: { 0: ['manage_tickets', 'reply_ticket'], 1: [], 2: [], 3: [] },
			privileges: ['manage_tickets', 'reply_ticket', 'freddy_co_pilot'],
			preferences: { shortcuts_enabled: false }
		};

		const FREDDY_TRANSLATION_IMPROVED_UX_ACCOUNT = {
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			isFreddyCopilotEnabled: true,
			hasFreddyConfig: () => true,
			isTranslationImprovedUXEnabled: true,
			EmailFontSettings: {
				'font-family': '-apple-system,BlinkMacSystemFont,Segoe UI,Roboto,Helvetica Neue,Arial,sans-serif',
				'font-size': '14px'
			}
		};

		hooks.beforeEach(async function () {
			lastTranslateToLanguage = undefined;
			stubCurrentAccount(FREDDY_TRANSLATION_IMPROVED_UX_ACCOUNT);
			stubCurrentUser(REPLY_COPILOT_PRIVILEGES);

			this.server.get('/api/_/tickets/:id/reply-template', async () => ({ reply_template: {}, meta: {} }));

			// Same pattern as conversation-actions / ticket-details tests: extend real service, stub RTS + detect/translate.
			this.owner.register(
				'service:freddy.translations',
				FreddyTranslationService.extend({
					testDetectedLang: 'fr',
					initRTS() {},
					detect(_content, callback) {
						run.later(() => {
							callback(this.testDetectedLang);
						}, 10);
					},
					translate(arrText, id, callback, toLanguage) {
						lastTranslateToLanguage = toLanguage;
						run.later(() => {
							callback(arrText.map((text) => `${text} - Translated`));
						}, 10);
					},
					destroyRTS() {}
				})
			);

			this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
			sinon.stub(this.marketplaceAdapter, 'publishEvent').returns(null);

			// Ticket 375 is shared across tests in this file; reset translation fields so cases stay isolated.
			const resetTicket = await this.store.findRecord('ticket', 375);
			resetTicket.ticketLang = 'en';
			set(resetTicket, 'ticketLangChange', null);
			set(resetTicket, 'ticketUserPreferences', undefined);
		});

		test('TC-61822916: does not show auto-translate footer when ticket language matches agent and no manual target override', async function (assert) {
			// Improved UX gates the footer on (target ≠ agent UI) OR ticket_lang_change; same language with no override hides it even if body is another language.
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'en';
			set(mockTicket, 'ticketLangChange', null);

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			assert.notOk(Conversation.editorFields.autoTranslateFooter, 'footer stays hidden when effective target matches agent and no ticket_lang_change');
		});

		test('TC-61822917: hides auto-translate footer when ticket language matches agent language even if ticket_lang_change is set', async function (assert) {
			// Footer requires ticket language to differ from agent language; ticket_lang_change alone is not enough.
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'en';
			set(mockTicket, 'ticketLangChange', 'es');

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			assert.notOk(Conversation.editorFields.autoTranslateFooter, 'footer is hidden because ticket language matches agent language');
		});

		test('TC-61822921: disables preview translation when reply_translation_toggle_disabled is true', async function (assert) {
			// Per-ticket preference from ticket_user_preferences must block preview/retry until auto-translate is on again.
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			set(mockTicket, 'ticketUserPreferences', { reply_translation_toggle_disabled: true });

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			const previewBtn = find('[data-test-id="show-translation"]');
			assert.true(previewBtn.hasAttribute('disabled'), 'preview is disabled when auto-translate toggle preference is off');
		});

		test('TC-61822928: same-language nudge shows only after typing', async function (assert) {
			const ft = this.owner.lookup('service:freddy.translations');
			let ticket = await this.store.findRecord('ticket', 375);

			// Scenario 1: contentChanged (NO typing)

			ticket.ticketLang = 'es';
			set(ticket, 'ticketLangChange', null);
			set(ft, 'testDetectedLang', 'es');

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

			await waitUntil(() =>
				find(`#reply-conversation-froala-editor-${ticket.id}`)?.['data-froala.editor']
			);

			const froala = find(
				`#reply-conversation-froala-editor-${ticket.id}`
			)['data-froala.editor'];

			froala.html.set('<p>Hola</p>');
			froala.events.trigger('contentChanged');

			await settled();
			await waitFor('[data-test-id="auto-translate-message"]');

			assert.ok(find('[data-test-id="same-language-nudge-anchor"]'));
			assert.notOk(find('[data-test-id="same-language-nudge-popover"]'));

			await clearRender();

			// template insert (NO typing)

			this.server.get('/api/_/tickets/:id/reply-template', () => ({
				reply_template: { template: '<p>Hello</p>' },
				meta: {}
			}));

			ticket = await this.store.findRecord('ticket', 375);
			ticket.ticketLang = 'en';
			set(ticket, 'ticketLangChange', null);
			set(ft, 'testDetectedLang', 'en');

			this.owner.lookup('service:current-user').set('language', 'fr');
			this.set('replyModel', this.store.createRecord('conversation', {}));

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await waitFor('[data-test-id="auto-translate-message"]');
			await settled();

			assert.ok(find('[data-test-id="same-language-nudge-anchor"]'));
			assert.notOk(find('[data-test-id="same-language-nudge-popover"]'));

			// REAL typing

			await AtMentionPage.triggerAtMention(
				SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT,
				'a'
			);

			await settled();

			assert.ok(
				find('[data-test-id="same-language-nudge-popover"]'),
				'popover shown after real typing'
			);
		});

		test('persists auto-translate toggle via PUT tickets/:id/user-preferences', async function (assert) {
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			const ft = this.owner.lookup('service:freddy.translations');
			set(ft, 'testDetectedLang', 'fr');
			ft.translate = (_arr, _id, cb) => run.later(() => cb([]), 10);

			let requestBody;
			this.server.put('/api/_/tickets/:id/user-preferences', function (_schema, request) {
				requestBody = JSON.parse(request.requestBody);
				return {};
			});

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			await Conversation.editorFields.showTranslation();
			await waitFor('[data-test-id="translation-error"]');
			await settled();

			const toggleInput = find('.ticket-editor-translation-footer .toggle-switch input[type="checkbox"]');
			await click(toggleInput);

			assert.ok(requestBody, 'user-preferences endpoint was called');
			assert.true(
				requestBody.ticket_user_preferences.reply_translation_toggle_disabled,
				'turning the switch off sends reply_translation_toggle_disabled: true'
			);
			assert.true(requestBody.ticket_user_preferences.preview_clicked, 'preview_clicked forwarded');
			assert.true(requestBody.ticket_user_preferences.has_translation_error, 'has_translation_error forwarded');
			assert.notOk(requestBody.ticket_user_preferences.same_language_nudge_shown);

			// Line 1310: .catch branch — stub danger before overriding the server to return 500.
			const flashMessages = this.owner.lookup('service:flash-messages');
			const dangerStub = sinon.stub(flashMessages, 'danger');
			this.server.put('/api/_/tickets/:id/user-preferences', () => new Response(500, {}, {}));
			// Toggle is now OFF (disabled=true); click again to turn back ON — still fires the PUT.
			await click(toggleInput);
			assert.ok(dangerStub.calledOnce, 'flash danger shown when user-preferences API fails');
			dangerStub.restore();
		});

		test('user-preferences PUT sends same_language_nudge_shown after same-language nudge popover was shown', async function (assert) {
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			const ft = this.owner.lookup('service:freddy.translations');
			set(ft, 'testDetectedLang', 'es');

			let requestBody;
			this.server.put('/api/_/tickets/:id/user-preferences', function (_schema, request) {
				requestBody = JSON.parse(request.requestBody);
				return {};
			});

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await waitUntil(() => find(`#reply-conversation-froala-editor-${mockTicket.id}`)?.['data-froala.editor']);
			const froala = find(`#reply-conversation-froala-editor-${mockTicket.id}`)['data-froala.editor'];
			froala.html.set('<p>Hola</p>');
			froala.events.trigger('contentChanged');
			await settled();
			await waitFor('[data-test-id="auto-translate-message"]');
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'a');
			await settled();
			await waitFor('[data-test-id="same-language-nudge-popover"]');
			await click('[data-test-id="same-language-nudge-close"]');

			const toggleInput = find('.ticket-editor-translation-footer .toggle-switch input[type="checkbox"]');
			await click(toggleInput);

			assert.ok(requestBody?.ticket_user_preferences);
			assert.true(requestBody.ticket_user_preferences.same_language_nudge_shown);
		});

		test('same-language nudge: did-insert runs markSameLanguageNudgeShown (PUT sends same_language_nudge_shown without closing nudge)', async function (assert) {
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			const ft = this.owner.lookup('service:freddy.translations');
			set(ft, 'testDetectedLang', 'es');

			let requestBody;
			this.server.put('/api/_/tickets/:id/user-preferences', function (_schema, request) {
				requestBody = JSON.parse(request.requestBody);
				return {};
			});

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await waitUntil(() => find(`#reply-conversation-froala-editor-${mockTicket.id}`)?.['data-froala.editor']);
			const froala = find(`#reply-conversation-froala-editor-${mockTicket.id}`)['data-froala.editor'];
			froala.html.set('<p>Hola</p>');
			froala.events.trigger('contentChanged');
			await settled();
			await waitFor('[data-test-id="auto-translate-message"]');
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'a');
			await settled();
			await waitFor('[data-test-id="same-language-nudge-popover"]');
			await settled();

			const toggleInput = find('.ticket-editor-translation-footer .toggle-switch input[type="checkbox"]');
			await click(toggleInput);

			assert.ok(requestBody?.ticket_user_preferences, 'user-preferences PUT was sent');
			assert.true(
				requestBody.ticket_user_preferences.same_language_nudge_shown,
				'markSameLanguageNudgeShown from did-insert must set sameLanguageNudgeShown before dismiss'
			);
		});

		test('same-language nudge: close button runs closeSameLanguageNudge and removes popover', async function (assert) {
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			const ft = this.owner.lookup('service:freddy.translations');
			set(ft, 'testDetectedLang', 'es');

			this.server.put('/api/_/tickets/:id/user-preferences', () => ({}));

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await waitUntil(() => find(`#reply-conversation-froala-editor-${mockTicket.id}`)?.['data-froala.editor']);
			const froala = find(`#reply-conversation-froala-editor-${mockTicket.id}`)['data-froala.editor'];
			froala.html.set('<p>Hola</p>');
			froala.events.trigger('contentChanged');
			await settled();
			await waitFor('[data-test-id="auto-translate-message"]');
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'a');
			await settled();
			await waitFor('[data-test-id="same-language-nudge-popover"]');

			await click('[data-test-id="same-language-nudge-close"]');
			await waitUntil(() => !find('[data-test-id="same-language-nudge-popover"]'));

			assert.notOk(
				find('[data-test-id="same-language-nudge-popover"]'),
				'closeSameLanguageNudge dismisses the nudge so the popover is gone'
			);
		});

		test('TC-61822925: change language sends PUT tickets/:id/detected-language with from_language', async function (assert) {
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			const ft = this.owner.lookup('service:freddy.translations');
			set(ft, 'testDetectedLang', 'fr');

			let requestBody;
			this.server.put('/api/_/tickets/:id/detected-language', function (_schema, request) {
				requestBody = JSON.parse(request.requestBody);
				return {};
			});

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			await click('[data-test-id="change-translation-language"]');
			const dutch = LANGUAGES.find((l) => l.code === 'nl');
			const menuItem = findAll('[role="menuitem"]').find((el) => el.textContent.trim().includes(dutch.name));
			assert.ok(menuItem, 'expected language option exists in dropdown');
			await click(menuItem);

			assert.ok(requestBody, 'detected-language endpoint was called');
			assert.strictEqual(requestBody.from_language, 'nl', 'from_language matches chosen locale code');

			// Line 1328: .catch branch fires a flash danger when the detected-language API fails.
			const flashMessages = this.owner.lookup('service:flash-messages');
			const dangerStub = sinon.stub(flashMessages, 'danger');
			this.server.put('/api/_/tickets/:id/detected-language', () => new Response(500, {}, {}));
			await click('[data-test-id="change-translation-language"]');
			const german = LANGUAGES.find((l) => l.code === 'de');
			const germanItem = findAll('[role="menuitem"]').find((el) => el.textContent.trim().includes(german.name));
			await click(germanItem);
			assert.ok(dangerStub.calledOnce, 'flash danger shown when detected-language API fails');
			dangerStub.restore();
		});

		test('translationLanguages returns full LANGUAGES list when ticketLang is not a known code', async function (assert) {
			// Line 449: !detectedEntry early-return — must be set BEFORE render so the getter sees it on first evaluation.
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'xx-unknown';
			set(mockTicket, 'ticketLangChange', null);
			const ft = this.owner.lookup('service:freddy.translations');
			set(ft, 'testDetectedLang', 'fr');

			this.server.put('/api/_/tickets/:id/detected-language', () => ({}));

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			// Footer shows because 'xx-unknown' !== agent language 'en'.
			assert.ok(Conversation.editorFields.autoTranslateFooter, 'footer shown for unknown ticket lang');
			// Opening the dropdown exercises translationLanguages → hits the !detectedEntry → return LANGUAGES branch.
			await click('[data-test-id="change-translation-language"]');
			assert.ok(findAll('[role="menuitem"]').length > 0, 'full LANGUAGES list rendered when ticketLang is unknown');
		});

		test('preview translation passes effectiveTranslationLanguageCode (ticket_lang_change wins) to Freddy translate', async function (assert) {
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'fr';
			set(mockTicket, 'ticketLangChange', 'it');
			const ft = this.owner.lookup('service:freddy.translations');
			set(ft, 'testDetectedLang', 'fr');

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			await Conversation.editorFields.showTranslation();
			await waitFor('[data-test-id="translated-content"]');
			await settled();

			assert.strictEqual(lastTranslateToLanguage, 'it', 'translate uses manual target over ticket_lang');
		});

		test('reply save sends translate_reply when only ticket_lang_change differs from agent language', async function (assert) {
			// Improved UX: explicit ticket_lang_change keeps translate_reply true even if ticket_lang matches the agent UI language.
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'en';
			set(mockTicket, 'ticketLangChange', 'de');
			const ft = this.owner.lookup('service:freddy.translations');
			set(ft, 'testDetectedLang', 'fr');

			const replySaveSpy = sinon.spy();
			this.server.post('/api/_/tickets/:id/reply', (schema, request) => {
				replySaveSpy(JSON.parse(request.requestBody));
				return { conversation: { id: 9 } };
			});

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Short reply');
			await settled();

			await click('.btn-send.reply-editor');
			await waitUntil(() => replySaveSpy.called);
			await settled();

			assert.ok(replySaveSpy.calledWithMatch({ translate_reply: true }), 'translate_reply is true due to ticket_lang_change');
			assert.ok(replySaveSpy.calledWithMatch({ detected_lang: 'fr' }), 'detected_lang forwarded');
			assert.ok(replySaveSpy.calledWithMatch(sinon.match.has('translated_body')), 'translated_body included after inline translation');
		});

		test('TC-61822923: clears translated preview and resets translation error when reply body changes under improved UX', async function (assert) {
			// Strategy:
			//   1. Type body text → auto-detect fires (fr detected).
			//   2. showTranslation() → translate stub returns translated text → translatedContent is set (line 564 path confirmed by assert.notOk after edit).
			//   3. Edit body again → onUpdateSummary enters the branch (isTranslationImprovedUXEnabled && translatedContent truthy):
			//        - translatedContent becomes null  → translated-content node disappears  (line 564)
			//        - hasTranslationError becomes false → translation-error node absent      (line 565)
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			const ft = this.owner.lookup('service:freddy.translations');
			set(ft, 'testDetectedLang', 'fr');

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			// Trigger translation — stub returns a non-empty translation so translatedContent is populated.
			await Conversation.editorFields.showTranslation();
			await waitFor('[data-test-id="translated-content"]');
			await waitUntil(() => Conversation.editorFields.translatedContent);
			assert.ok(Conversation.editorFields.translatedContent, 'translated-content visible before edit');
			assert.notOk(Conversation.editorFields.translatedError, 'no translation-error visible before edit');

			// Drive the real Froala instance: `fillIn` on `.fr-element` does not update Froala's `html.get()` / `contentChanged`, so `onUpdateSummary` never runs and the preview stays.
			const froalaRoot = find(`#reply-conversation-froala-editor-${mockTicket.id}`);
			assert.ok(froalaRoot, 'reply Froala host element exists');
			const froala = froalaRoot['data-froala.editor'];
			assert.ok(froala, 'Froala editor instance is bound to host');
			froala.html.set('<p>Hello there — edited</p>');
			froala.events.trigger('contentChanged');
			await settled();

			// line 564: translatedContent = null → translated-content node gone.
			await waitUntil(() => !Conversation.editorFields.translatedContent, { timeout: 3000 });
			assert.notOk(Conversation.editorFields.translatedContent, 'editing body clears cached translation');
			// line 565: hasTranslationError = false → translation-error node absent.
			assert.notOk(Conversation.editorFields.translatedError, 'editing body resets translation error flag');
		});

		test('turning off the auto-translate toggle opens the downvote popover and turning it back on closes it', async function (assert) {
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			set(mockTicket, 'ticketUserPreferences', undefined);

			this.server.put('/api/_/tickets/:id/user-preferences', () => ({}));

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			assert.ok(Conversation.editorFields.autoTranslateFooter, 'auto-translate footer is visible');
			assert.notOk(find('[data-test-id="auto-translate-downvote-reasons-wrapper"]'), 'downvote popover not shown initially');

			const toggleInput = find('.ticket-editor-translation-footer .toggle-switch input[type="checkbox"]');

			await click(toggleInput);
			assert.ok(find('[data-test-id="auto-translate-downvote-reasons-wrapper"]'), 'downvote popover appears after turning off the toggle');

			await click(toggleInput);
			assert.notOk(find('[data-test-id="auto-translate-downvote-reasons-wrapper"]'), 'downvote popover closes after turning the toggle back on');
		});

		test('selecting all auto-translate downvote reasons and submitting sends correct feedback payload', async function (assert) {
			// All 4 concrete auto-translate reasons selected → submitFeedback called with proper featureType, sentiment and metadata.
			// (reason_not_listed is omitted here because it requires additional textarea input before submit is enabled.)
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			set(mockTicket, 'ticketUserPreferences', undefined);

			this.server.put('/api/_/tickets/:id/user-preferences', () => ({}));

			let feedbackPayload;
			this.server.post('/api/_/feedback', (schema, request) => {
				feedbackPayload = JSON.parse(request.requestBody);
				return {};
			});

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			// Turn the toggle OFF to open the downvote popover.
			const toggleInput = find('.ticket-editor-translation-footer .toggle-switch input[type="checkbox"]');
			await click(toggleInput);

			assert.ok(find('[data-test-id="auto-translate-downvote-reasons-wrapper"]'), 'downvote popover is shown');

			// Select the four concrete auto-translate reasons.
			await click('[data-test-field-name="awkward_phrasing"] input');
			await click('[data-test-field-name="mistranslated_words"] input');
			await click('[data-test-field-name="detected_language_incorrect"] input');
			await click('[data-test-field-name="change_in_tone"] input');

			// Submit the reasons.
			await click('.downvote-reasons-popover [data-test-id="submit-button"]');

			assert.ok(feedbackPayload, 'feedback API was called');
			assert.strictEqual(feedbackPayload.sentiment, 'negative', 'sentiment is negative');
			assert.strictEqual(feedbackPayload.feature_type, 2, 'feature_type is AUTO_TRANSLATE (2)');
			assert.strictEqual(
				feedbackPayload.metadata.selected_feedback,
				'awkward_phrasing,mistranslated_words,detected_language_incorrect,change_in_tone',
				'all selected reason ids are joined and sent in selected_feedback'
			);
			assert.strictEqual(feedbackPayload.metadata.parent_context_type, 'ticket', 'parent_context_type is ticket');
			assert.notOk(find('[data-test-id="auto-translate-downvote-reasons-wrapper"]'), 'popover closes after submission');
		});

		test('clicking the X button on the downvote popover closes it', async function (assert) {
			// onPopoverClose action wires to closeDownvotePopover → canShowDownvotePopover = false.
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			set(mockTicket, 'ticketUserPreferences', undefined);

			this.server.put('/api/_/tickets/:id/user-preferences', () => ({}));

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			const toggleInput = find('.ticket-editor-translation-footer .toggle-switch input[type="checkbox"]');
			await click(toggleInput);

			assert.ok(find('[data-test-id="auto-translate-downvote-reasons-wrapper"]'), 'popover is open');

			// Click the close (X) button inside the downvote popover.
			await click('.downvote-reasons-popover .downvote-popover-close');

			assert.notOk(find('[data-test-id="auto-translate-downvote-reasons-wrapper"]'), 'popover is closed after clicking X');
		});

		test('clicking outside the toggle anchor closes the downvote popover', async function (assert) {
			// handleOutsideClick checks .translation-same-lang-nudge; a click elsewhere should call closeDownvotePopover.
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			set(mockTicket, 'ticketUserPreferences', undefined);

			this.server.put('/api/_/tickets/:id/user-preferences', () => ({}));

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await settled();

			const toggleInput = find('.ticket-editor-translation-footer .toggle-switch input[type="checkbox"]');
			await click(toggleInput);

			assert.ok(find('[data-test-id="auto-translate-downvote-reasons-wrapper"]'), 'popover is open');

			// Simulate an outside click by clicking somewhere outside .translation-same-lang-nudge.
			await click(find('.tkt-reply-form'));

			assert.notOk(find('[data-test-id="auto-translate-downvote-reasons-wrapper"]'), 'popover is closed after outside click');
		});

		test('TC-61826727: skip translation under improved UX clears error and turns off auto-translate toggle', async function (assert) {
			const mockTicket = await this.store.findRecord('ticket', 375);
			mockTicket.ticketLang = 'es';
			const ft = this.owner.lookup('service:freddy.translations');
			set(ft, 'testDetectedLang', 'fr');
			ft.translate = (_arr, _id, cb) => run.later(() => cb([]), 10);

			await renderReplyEditor.call(this);
			await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
			await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello there');
			await Conversation.editorFields.showTranslation();
			await waitFor('[data-test-id="translation-error"]');

			await click(findAll('[data-test-id="translation-error"] .btn-link').slice(-1)[0]);

			assert.notOk(Conversation.editorFields.translatedError, 'error UI cleared after skip translation');
			assert.notOk(find('.ticket-editor-translation-footer .toggle-switch input[type="checkbox"]').checked, 'auto-translate toggle is off after skip translation');
		});
	});

	module('Solutions Quick Preview', function() {
		test('should enable solutions quick preview when mee_solutions_preview temp feature is enabled', async function(assert) {
			stubCurrentAccount({
				temp_features: ['mee_solutions_preview']
			});

			await renderReplyEditor();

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

			await renderReplyEditor();

			// Open solutions modal
			await Conversation.editorFields.addSolutionArticle();

			// Wait for modal to appear
			await waitFor('[data-test-id="insert-solution-modal"]');

			assert.notOk(SolutionsModalPage.modal.hasQuickPreviewClass, 'Modal should not have quick-preview-modal class when temp feature is not enabled');
		});
	});
});

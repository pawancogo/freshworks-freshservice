import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor, settled, triggerEvent, click, findAll } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import Service from "@ember/service";
import { run } from '@ember/runloop';
import { tick } from 'freshservice/tests/lib/utils';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { HTTP_STATUS_CODES } from "freshservice/constants/http-status-codes";
import AtMentionPage, { SELECTORS } from 'freshservice/tests/pages/components/module-tickets/at-mention';
import FreddyTranslationService from 'freshservice/services/freddy/translations';
import sinon from 'sinon';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { A } from '@ember/array';
import replyTemplates from 'freshservice/mirage/fixtures/reply-template';
import ReplyUsingAi from 'freshservice/tests/pages/components/module-tickets/reply-using-ai';

//pages
import Conversation from 'freshservice/tests/pages/components/module-tickets/conversation';
import freddySuggestion from 'freshservice/tests/pages/components/module-tickets/freddy-suggestion';
import { TRS_SOURCES } from 'freshservice/services/metrics/trs';

class MockSocketsTicketDetailsAgentCollisionRtsService extends Service {
  viewersIds = [];
  repliersIds = [];

  subscribeReplyEvent() {}
  unSubscribeReplyEvent() {}
  channel() {}
}

class MockSocketsTicketDetailsFreddyRtsService extends Service {
  // dummy attr used to toggle whether the response should be received from cache or RTS
  fromCache = false;
  hasErros = false;
  hasErrorCodes = false;
  subscribeFreddyChannel(callback, messageHandler) {

	if(this.fromCache) {
	  callback(); // cache
	} else if(this.hasErrors) {
	  messageHandler({msg: `{"generated_text": null}`});
	} else if (this.hasErrorCodes) {
	  messageHandler({
		msg: `{"generated_text":"null","message_id":null,"errors":{"code":"ERROR","message":"no instructions found"}}`
	  });
	} else {
	  messageHandler({msg: `{"generated_text": "${SAMPLE_SUGGESTION_TEXT}", "prompt_io_trace_id": "1234"}`}); // RTS
	}
  }
  unSubscribeFreddyChannel(callback) {
	callback?.();
  }
}

const SAMPLE_SUGGESTION_TEXT = 'sample generated text';

const FREDDY_ACCOUNT = {
	isSingleWsMode: true,
	isMultiWorkspaceMode: false,
  features: ['predictive_intelligence', 'freddy_transations'],
  temp_features: ['response_suggester', 'freddy_translations'],
  subscription: {},
  isFreddyCopilotEnabled: true,
  hasFreddyConfig: () => true,
  EmailFontSettings: {
	'font-family': '-apple-system,BlinkMacSystemFont,Segoe UI,Roboto,Helvetica Neue,Arial,sans-serif',
	'font-size': '14px'
  }
};

const FREDDY_ACCOUNT_WITH_RESPONSE_SUGGESTER = { ...FREDDY_ACCOUNT, isResponseSuggesterEnabled: true };

const REPLY_PRIVILLEGE = {
  scoped_privileges: { 0: ['manage_tickets', 'reply_ticket'], 1: [], 2: [], 3: [] },
  privileges: ['manage_tickets', 'reply_ticket', 'freddy_co_pilot'],
  preferences: { shortcuts_enabled: false }
};

const REPLY_SUGGESTER_PRIVILLEGE = {
  scoped_privileges: { 0: ['manage_tickets', 'reply_ticket', 'reply_suggester'], 1: [], 2: [], 3: [] },
  privileges: ['manage_tickets', 'reply_ticket', 'freddy_co_pilot', 'reply_suggester'],
  preferences: { shortcuts_enabled: false }
}

module('Integration | Component | module-tickets/details/conversation-actions', function(hooks) {
  setupRenderingTest(hooks);
  setupSinonSandbox(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupFroalaEditor(hooks)

  hooks.beforeEach(async function(){
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
	this.store = this.owner.lookup('service:store');
	this.sinon = getSinonContext();
	this.server.loadFixtures("tickets");
	this.server.loadFixtures("users");
	this.server.loadFixtures("email_configs");

	const mockTicket = await this.store.findRecord('ticket', 375);
	this.set('model', mockTicket);
	this.set('updateActionType', () => {});
	this.set('focusEditor', () => {});
	this.set('cancelAction', () => {});
	this.set('updateConversationList', () => {});
	this.set('openGrantShareAccessModal', () => {});
	// eslint-disable-next-line ember/no-classic-classes	
	this.owner.register("service:socket-actions-rts", Service.extend({}));
	this.owner.register(
	  "service:sockets.ticket-details-agent-collision-rts",
	  MockSocketsTicketDetailsAgentCollisionRtsService
	);
	this.owner.register(
	  "service:sockets.ticket-details-freddy-rts",
	  MockSocketsTicketDetailsFreddyRtsService
	);

	this.owner.register('service:freddy.translations', FreddyTranslationService.extend({
	  initRTS() { },
	  detect(content, callback) {
		if (content.text === 'Failure') {
		  // Do nothing
		} else {
		  run.later(() => { callback('fr')}, 10);
		}
	  },
	  // eslint-disable-next-line no-unused-vars
	  translate(arrText, id, callback, toLanguage) {
		run.later(() => {
		  if (arrText[0].length > 150) {
			callback([]); // mocking failure
			return;
		  }
		  callback(arrText.map(text => `${text} - Translated`));
		}, 10);
	  },
	  destroyRTS() { }
	}));

	this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
	this.freddyRTSService = this.owner.lookup('service:sockets.ticket-details-freddy-rts');
	sinon.stub(this.marketplaceAdapter, 'publishEvent').returns(null);
  });

  async function renderConversationActions() {

	await render(hbs`<ModuleTickets::Details::ConversationActions
			@ticketModel={{this.model}}
			@openGrantShareAccessModal = {{this.openGrantShareAccessModal}}
			@updateConversationList = {{this.updateConversationList}} @page="ticket" />`);
  }

  async function renderConversationActionReply() {
	let replyModel = this.store.createRecord('conversation', {});
	let freddySuggestions = {
	  "solutions": [
		{
		  "id": "1",
		  "title": "Test Article",
		  "url": null,
		  "is_published": true
		}
	  ],
	  "detectedLanguage": "en"
	}
	this.set('convoCreateSuccessCallback', () => { });
	this.set('uniqueId', this.model.id);
	this.set('replyModel', replyModel);
	this.set('updateReplyDraftData', () => { });
	this.set('freddySuggestions', freddySuggestions);

	await render(hbs`<ModuleTickets::Details::ConversationActions::Reply
		  @ticketModel      = {{ this.model }}
		  @updateActionType = {{ this.updateActionType }}
		  @cancelAction     = {{ this.cancelAction }}
		  @focusEditor	    = {{ this.focusEditor}}
		  @convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
		  @uniqueId         = {{this.uniqueId}}
		  @replyModel       = {{this.replyModel}}
		  @updateReplyDraftData = {{this.updateReplyDraftData}}
		  @hasGenerateResponse  = {{true}}
		  @freddySuggestions			= {{this.freddySuggestions}}
		/>`);

  }

  test('should not show reply and forward button if user doesnot have reply ticket and forward ticket privilege', async function(assert) {

	let currentUserPrivilege = {
	  scoped_privileges: { 0: ['manage_tickets'], 1: [], 2: [], 3: [] },
	  privileges: ['manage_tickets']
	};

	stubCurrentUser(currentUserPrivilege);

	// Act
	await renderConversationActions();

	assert.ok(Conversation.conversationActionsExists);

	assert.notOk(Conversation.conversationActions.replyBtnExists);
	assert.notOk(Conversation.conversationActions.forwardBtnExists);
	assert.ok(Conversation.conversationActions.addNoteBtnExists);
  });

  test('Should render coversation action buttons', async function(assert) {
	// Set any properties with this.set('myProperty', 'value');
	// Handle any actions with this.set('myAction', function(val) { ... });
	stubCurrentUser(REPLY_PRIVILLEGE);
	// Act
	await renderConversationActions();

	assert.ok(Conversation.conversationActionsExists);

  });

  test('should open reply editor on clicking reply button', async function(assert) {

	stubCurrentUser(REPLY_PRIVILLEGE);
	stubCurrentAccount();

	// Act
	await renderConversationActions();

	await Conversation.conversationActions.openReplyEditor();

	let replyModel = this.store.createRecord('conversation', {});
	this.set('convoCreateSuccessCallback', () => {});
	this.set('uniqueId', this.model.id);
	this.set('replyModel', replyModel);
	this.set('updateReplyDraftData', () => {});

	await render(hbs`<ModuleTickets::Details::ConversationActions::Reply
		  @ticketModel      = {{ this.model }}
		  @updateActionType = {{ this.updateActionType }}
		  @cancelAction     = {{ this.cancelAction }}
		  @focusEditor	    = {{ this.focusEditor}}
		  @convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
		  @uniqueId         = {{this.uniqueId}}
		  @replyModel       = {{this.replyModel}}
		  @updateReplyDraftData = {{this.updateReplyDraftData}}
		/>`);

	assert.ok(Conversation.conversationActions.replyEditorExists);
  });

  test('should open forward editor on clicking forward button', async function(assert) {

	let currentUserPrivilege = {
	  scoped_privileges: { 0: ['manage_tickets', 'forward_ticket'], 1: [], 2: [], 3: [] },
	  privileges: ['manage_tickets', 'forward_ticket']
	};

	stubCurrentUser(currentUserPrivilege);

	// Act
	await renderConversationActions();

	await Conversation.conversationActions.openForwardEditor();

	let forwardModel = this.store.createRecord('conversation', {});
	this.set('convoCreateSuccessCallback', () => {});
	this.set('forwardModel', forwardModel);
	this.set('uniqueId', this.model.id);

	await render(hbs`<ModuleTickets::Details::ConversationActions::Forward
		  @ticketModel              = {{ this.model }}
		  @updateActionType         = {{ this.updateActionType }}
		  @cancelAction             = {{ this.cancelAction }}
		  @focusEditor	            = {{ this.focusEditor}}
		  @convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
		  @uniqueId					= {{this.uniqueId}}
		  @forwardModel				= {{this.forwardModel}} />`);

	assert.ok(Conversation.conversationActions.forwardEditorExists);
  });

  test('should open add note editor on clicking add note button', async function(assert) {
	stubCurrentUser(REPLY_PRIVILLEGE);

	// Act
	await renderConversationActions();

	await Conversation.conversationActions.openAddNoteEditor();

	let noteModel = this.store.createRecord('conversation', {});
	this.set('noteModel', noteModel);
	this.set('uniqueId', this.model.id);

	await render(hbs`<ModuleTickets::Details::ConversationActions::Note
		  @ticketModel              = {{ this.model }}
		  @updateActionType         = {{ this.updateActionType }}
		  @cancelAction             = {{ this.cancelAction }}
		  @focusEditor	            = {{ this.focusEditor}}
		  @convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
		  @uniqueId					  = {{this.uniqueId}}
		  @noteModel					= {{this.noteModel}} />`);

	assert.ok(Conversation.conversationActions.addNoteEditorExists);
  });

  test('Should not show generate response button when account does not have predictive_intelligence feature', async function(assert) {
	this.server.loadFixtures('articles');

	stubCurrentAccount({
	  features: []
	});

	stubCurrentUser(REPLY_PRIVILLEGE);
	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	assert.notOk(freddySuggestion.generateResponseButtonExists, 'Freddy response suggestor button not visible');
  });

  test('Should not show generate response button when reply is already suggested', async function(assert) {
	this.server.loadFixtures('articles');
	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	// We fetch whether reply is already suggested or not from reply-template endpoint
	this.server.get('/api/_/tickets/:id/reply-template', async () => ({reply_template: { response_suggested: true }}));

	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	assert.notOk(freddySuggestion.generateResponseButtonExists, 'Freddy response suggestor button not visible');
  });

  test('Should not show generate response button when there are no relevant articles to the ticket', async function(assert) {
	// not loading article fixutures to simulate no articles
	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	assert.notOk(freddySuggestion.generateResponseButtonExists, 'Freddy response suggestor button not visible');
  });

  test('Should call reply draft save after external content insertion like canned response', async function (assert) {
	const replyDraftSpy = sinon.spy();
	this.server.post('/api/_/tickets/:id/reply_draft', (schema, request) => {
	  replyDraftSpy(JSON.parse(request.requestBody));
	  return { success: true };
	});

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	await Conversation.editorFields.cannedResponse();
	await Conversation.editorFields.cannedResponseAdd();
	assert.ok(replyDraftSpy.called, 'Draft call is made after canned response insert');
  });

  test('Should show auto translate footer in reply editor if language typed is different from ticket language', async function (assert) {
	const mockTicket = await this.store.findRecord('ticket', 375);
	mockTicket.ticketLang = '-'; // Initially set to unsupported

	this.server.get('/api/_/tickets/:id/reply_draft', () => { return ['<div>draft text</div><div></div><div class="freshdesk_quote"><blockquote class="freshdesk_quote">Quoted</blockquote></div>']; });
	this.server.post('/api/_/tickets/:id/reply', () => { return { conversation: { id: 9 } }; });

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();

	assert.ok(Conversation.conversationActions.replyEditorExists, 'Reply editor already open since draft is present');
	mockTicket.ticketLang = 'es'; // Set to a supported language

	// Adding some text in the editor
	await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
	await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Test Text');
	await settled();

	assert.equal(Conversation.editorFields.autoTranslateMessageText, this.intl.t('fs.tickets.conversations.auto_translate_footer', { language: 'Spanish' }));
  });

  test('Should send translated content in request if language typed is different from ticket language', async function (assert) {
	const mockTicket = await this.store.findRecord('ticket', 375);
	mockTicket.ticketLang = 'es';

	const replySaveSpy = sinon.spy();
	this.server.post('/api/_/tickets/:id/reply', (schema, request) => {
	  replySaveSpy(JSON.parse(request.requestBody));
	  return { conversation: { id: 9 } };
	});

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	// Typing some text in the editor
	await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
	await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Some sample text typed in editor');
	await settled();

	assert.equal(Conversation.editorFields.autoTranslateMessageText, this.intl.t('fs.tickets.conversations.auto_translate_footer', { language: 'Spanish' }));

	await Conversation.editorFields.showTranslation();
	await waitFor('.ticket-editor-translated-section');

	await Conversation.editorFields.noteEditorSend();

	assert.ok(replySaveSpy.calledWithMatch({ translate_reply: true }), 'translate_reply sent in request');
	assert.ok(replySaveSpy.calledWithMatch({ detected_lang: 'fr' }), 'detected_lang sent in request');
	assert.ok(replySaveSpy.calledWithMatch(sinon.match.has('translated_body')), 'translated_body sent in request');
	assert.notOk(Conversation.conversationActions.replyEditorExists, 'Reply editor closed after save');
  });

  test('Should call metrics API with correct payloads when show translation link is clicked', async function (assert) {
	const ticketId = 375;
	const mockTicket = await this.store.findRecord('ticket', 375);
	mockTicket.ticketLang = 'es';
	const expectedPayloads = [
	  {
		path: '/translator/click',
		payload: {
		  module_name: 'Ticket',
		  module_id: String(ticketId),
		  feature_name: 'translator',
		  event_type: 'click',
		  metric_type: 'reply_translated'
		}
	  }
	];

	const freddyAddonsService = this.owner.lookup('service:freddy/addon');
	const performSpy = this.sinon.spy(freddyAddonsService.logMetricsApi, 'perform');

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();

	await Conversation.conversationActions.openReplyEditor();
	await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
	await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Test Text');
	await settled();
	await Conversation.editorFields.showTranslation();
	assert.ok(performSpy.calledOnce, 'Should call Metrics API on click of show translation link');
	assert.deepEqual(performSpy.firstCall.args[0], expectedPayloads[0], 'First metrics call payload is correct');
  });

  test('Should not send reply if translation fails', async function (assert) {
	const mockTicket = await this.store.findRecord('ticket', 375);
	mockTicket.ticketLang = 'es';

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	// Typing some text in the editor that will cause error
	await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
	await AtMentionPage.triggerAtMentionFast(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Some very very very very very very very very very very very very very very very very very very very very very very very very very very very very very very very long text');
	await settled();

	await Conversation.editorFields.noteEditorSend();

	await waitFor('[data-test-id="translation-error"]');
	assert.ok(Conversation.editorFields.translatedError, 'Translated error');
  });

  test('Should fetch and send translation on reply send click', async function (assert) {
	const mockTicket = await this.store.findRecord('ticket', 375);
	mockTicket.ticketLang = 'es';

	const replySaveSpy = sinon.spy();
	this.server.post('/api/_/tickets/:id/reply', (schema, request) => {
	  replySaveSpy(JSON.parse(request.requestBody));
	  return { conversation: { id: 9 } };
	});

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	// Typing some text in the editor
	await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Some sample text typed in editor');
	await settled();

	await Conversation.editorFields.noteEditorSend();

	assert.ok(replySaveSpy.calledWithMatch({ translate_reply: true }), 'translate_reply sent in request');
	assert.ok(replySaveSpy.calledWithMatch({ detected_lang: 'fr' }), 'detected_lang sent in request');
	assert.ok(replySaveSpy.calledWithMatch(sinon.match.has('translated_body')), 'translated_body sent in request');
	assert.notOk(Conversation.conversationActions.replyEditorExists, 'Reply editor closed after save');
  });

  test('Should not send translation related params in reply save request if reply translation feature is not enabled', async function (assert) {
	const mockTicket = await this.store.findRecord('ticket', 375);
	mockTicket.ticketLang = 'es';

	const replySaveSpy = sinon.spy();
	this.server.post('/api/_/tickets/:id/reply', (schema, request) => {
	  replySaveSpy(JSON.parse(request.requestBody));
	  return { conversation: { id: 9 } };
	});

	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	// Typing some text in the editor
	await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
	await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Some sample text typed in editor');
	await settled();

	await Conversation.editorFields.noteEditorSend();

	assert.ok(replySaveSpy.calledWithMatch(sinon.match.has('body')), 'body sent in request');
	assert.notOk(replySaveSpy.calledWithMatch(sinon.match.has('translate_reply')), 'translate_reply not sent in request');
	assert.notOk(replySaveSpy.calledWithMatch(sinon.match.has('translated_body')), 'translated_body not sent in request');
	assert.notOk(replySaveSpy.calledWithMatch(sinon.match.has('detected_lang')), 'detected_lang not sent in request');
	assert.notOk(Conversation.conversationActions.replyEditorExists, 'Reply editor closed after save');
  });

  test('Should show translated content in reply editor when clicking on "Show Translation" on auto translate footer', async function (assert) {
	const mockTicket = await this.store.findRecord('ticket', 375);
	mockTicket.ticketLang = 'zh-CN'; // Set ticket language to Chinese (Simplified)

	const replySaveSpy = sinon.spy();
	this.server.post('/api/_/tickets/:id/reply', (schema, request) => {
	  replySaveSpy(JSON.parse(request.requestBody));
	  return { conversation: { id: 9 } };
	});

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	assert.ok(Conversation.conversationActions.replyEditorExists, 'Reply editor is opened');

	// Typing some text in the editor
	await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
	await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Some sample text typed in editor');
	await settled();

	assert.equal(Conversation.editorFields.autoTranslateMessageText, this.intl.t('fs.tickets.conversations.auto_translate_footer', { language: 'Chinese' }));

	await Conversation.editorFields.showTranslation();
	await waitFor('.ticket-editor-translated-section');
	assert.ok(Conversation.editorFields.translatedContent, 'Translated content is shown');

	// Edit the content again
	await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Some more text typed in editor');
	await settled();
	assert.notOk(Conversation.editorFields.translatedContent, 'Translated content is hidden after editing original content');

	await Conversation.editorFields.showTranslation();
	await waitFor('.ticket-editor-translated-section');
	assert.ok(Conversation.editorFields.translatedContent, 'Translated content is shown again');

	await Conversation.editorFields.deleteTranslation();
	assert.ok(Conversation.editorFields.deleteTranslationConfirmModal, 'Delete confirmation modal is opened');
	await Conversation.editorFields.confirmDeleteTranslation();
	assert.notOk(Conversation.editorFields.deleteTranslationConfirmModal, 'Delete confirm modal is closed');
	assert.notOk(Conversation.editorFields.translatedContent, 'Translated content is hidden after delete');

	await Conversation.editorFields.noteEditorSend();
	assert.ok(replySaveSpy.calledWithMatch({ translate_reply: false }), 'translate_reply sent as false since translation is deleted');
  });

  test('Should show error message in reply editor if translation has failed', async function (assert) {
	const mockTicket = await this.store.findRecord('ticket', 375);
	mockTicket.ticketLang = 'zh-CN';

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	// Typing some text in the editor
	await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
	await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Some sample text typed in editor');
	await settled();

	// Enter text that will cause translation failure
	await AtMentionPage.triggerAtMentionFast(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Some very very very very very very very very very very very very very very very very very very very very very very very very very very very very very very very long text');
	await settled();

	await Conversation.editorFields.showTranslation();

	await waitFor('[data-test-id="translation-error"]');
	assert.ok(Conversation.editorFields.translatedError, 'Translated error');
  });

  test('Should not show auto translate footer in reply editor if text is cleared', async function (assert) {
	const mockTicket = await this.store.findRecord('ticket', 375);
	mockTicket.ticketLang = 'zh-CN';

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	// Typing some text in the editor
	await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
	await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello');
	await settled();

	assert.ok(Conversation.editorFields.autoTranslateFooter, 'Auto translate footer is shown');

	this.currentAccount = {'hasFreddyConfig': () => {return false}};
	// Remove entered characters by backspace
	await AtMentionPage.removeAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT);
	await triggerEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'keyup');

	assert.notOk(Conversation.editorFields.autoTranslateFooter, 'Auto translate footer is not shown');
  });

  test('Should not keep Send button disabled if language detection has failed', async function (assert) {
	const mockTicket = await this.store.findRecord('ticket', 375);
	mockTicket.ticketLang = 'zh-CN';

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
	await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Failure'); // Detection will fail for this text
	await settled();

	await new Promise(resolve => {
	  setTimeout(resolve, 6000); // Wait for 6000ms to ensure we exceed the 5-second detection timeout
	});

	assert.notOk(Conversation.editorFields.noteEditorSendDisabled, 'Send button enabled');
  });

  test('Should reset language detection when text is pasted in reply editor', async function (assert) {
	const translationService = this.owner.lookup('service:freddy.translations');
	const mockTicket = await this.store.findRecord('ticket', 375);
	mockTicket.ticketLang = 'zh-CN';

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
	await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Hello');
	await settled();

	assert.ok(Conversation.editorFields.autoTranslateFooter, 'Auto translate footer is shown');

	const detectSpy = sinon.spy(translationService, 'detect');
	// Paste something in the editor
	await triggerEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'paste', { clipboardData: { types: ['text/html'], getData: () => "<div>Copied text</div>" } });

	assert.ok(detectSpy.called, 'Language detection is triggered');
	assert.ok(detectSpy.args[0][0].text.includes('Copied text'), 'Detect was called with text containing pasted content');
	assert.ok(Conversation.editorFields.autoTranslateFooter, 'Auto translate footer is shown again after language detection');
  });

  test('should replace the first div tag with span after pasting content in the editor', async function (assert) {
	stubCurrentUser(REPLY_PRIVILLEGE);
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

	await triggerEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'paste', {
	  clipboardData: {
		types: ['text/html'],
		getData: () => "<div id='pasted-content-id'>Some copied text</div>"
	  }
	});

	const pastedContent = document.getElementById('isPasted');
	assert.equal(pastedContent.innerText, 'Some copied text', 'Text pasted is present in the editor');
	assert.equal(pastedContent.tagName, 'SPAN', 'Pasted content tag is updated to span');
  });

  skip('Should display error message near button in case error attribute present in response', async function(assert) {
	this.server.loadFixtures('articles');
	this.freddyRTSService.fromCache = true;

	stubCurrentAccount(FREDDY_ACCOUNT);
	stubCurrentUser(REPLY_PRIVILLEGE);

	this.server.post("/api/_/tickets/:id/generate-article-summary", {} , HTTP_STATUS_CODES.InternalServerError);

	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();
	await freddySuggestion.generateResponse();

	assert.equal(freddySuggestion.generateResponseErrorText, this.intl.t('fs.tickets.conversations.generate_response_error'), 'generate response error visible');
  });

	test('Should insert the generated text in the reply editor from BE cache ', async function(assert) {
		this.server.loadFixtures('articles');
		this.freddyRTSService.fromCache = true;

		stubCurrentAccount({
			...FREDDY_ACCOUNT,
			isResponseSuggesterEnabled: true,
		});
		stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

		// value for generated_text in generate-article-summary response indicates that the text is from BE cache
		this.server.post('/api/_/tickets/:id/generate-article-summary', () => ({ generated_text: SAMPLE_SUGGESTION_TEXT, prompt_io_trace_id: "1234" }));

		// Act
		await renderConversationActions();
		await Conversation.conversationActions.openReplyEditor();
		await freddySuggestion.generateResponse();
		await triggerEvent(freddySuggestion.generateResponseButtonIsDisabled.scope, 'mouseenter');

		assert.ok(Conversation.editorFields.replyEditorText.includes(SAMPLE_SUGGESTION_TEXT), 'summary text inserted in reply editor');
	});

	test('Should show feedback buttons after response is generated from BE cache ', async function(assert) {
		this.server.loadFixtures('articles');
		this.freddyRTSService.fromCache = true;

		stubCurrentAccount({
			...FREDDY_ACCOUNT,
			isResponseSuggesterEnabled: true,
		});
		stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);
		this.server.post('/api/_/tickets/:id/generate-article-summary', () => ({ generated_text: SAMPLE_SUGGESTION_TEXT, prompt_io_trace_id: "1234" }));

		// Act
		await renderConversationActions();
		await Conversation.conversationActions.openReplyEditor();
		await freddySuggestion.generateResponse();
		await triggerEvent(freddySuggestion.generateResponseButtonIsDisabled.scope, 'mouseenter');

		assert.ok(Conversation.editorFields.replyEditorText.includes(SAMPLE_SUGGESTION_TEXT), 'summary text inserted in reply editor');
		assert.ok(freddySuggestion.feedbackBtnIsVisible, 'feedback buttons are visible');
  });

  test('Should insert the generated text in the reply editor from RTS ', async function(assert) {
	this.server.loadFixtures('articles');
	this.freddyRTSService.fromCache = false; // to fetch data from RTS

	stubCurrentAccount({
	  ...FREDDY_ACCOUNT,
	  isResponseSuggesterEnabled: true,
	});
	stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();
	await freddySuggestion.generateResponse();
	await triggerEvent(freddySuggestion.generateResponseButtonIsDisabled.scope, 'mouseenter');
	await tick(400);
	let tooltip = document.querySelector('.tippy-content');
	assert.dom(tooltip).exists('Tooltip is visible');
	assert.ok(Conversation.editorFields.replyEditorText.includes(SAMPLE_SUGGESTION_TEXT), 'summary text inserted in reply editor');

  });

	test('Should show feedback buttons after response is generated from RTS', async function(assert) {
		this.server.loadFixtures('articles');
		this.freddyRTSService.fromCache = false; // to fetch data from RTS

		stubCurrentAccount({
			...FREDDY_ACCOUNT,
			isResponseSuggesterEnabled: true,
		});
		stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

		// Act
		await renderConversationActions();
		await Conversation.conversationActions.openReplyEditor();
		await freddySuggestion.generateResponse();
		assert.ok(freddySuggestion.feedbackBtnIsVisible, 'feedback buttons are visible');
	});

	test('Should hide feedback buttons after generated response is cleared', async function(assert) {
		this.server.loadFixtures('articles');
		this.freddyRTSService.fromCache = false; // to fetch data from RTS

		stubCurrentAccount({
			...FREDDY_ACCOUNT,
			isResponseSuggesterEnabled: true,
		});
		stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

		await renderConversationActions();
		await Conversation.conversationActions.openReplyEditor();
		await freddySuggestion.generateResponse();
		assert.ok(freddySuggestion.feedbackBtnIsVisible, 'feedback buttons are visible');
		await Conversation.editorFields.replyEditorFill('');
		assert.notOk(freddySuggestion.feedbackBtnIsVisible, 'feedback buttons not visible after clearing');
	});

	test('Should show thank you banner on upvote and remove feedback buttons after 2 seconds', async function(assert) {
		this.server.loadFixtures('articles');
		this.freddyRTSService.fromCache = false; // to fetch data from RTS

		stubCurrentAccount({
			...FREDDY_ACCOUNT,
			isResponseSuggesterEnabled: true,
		});
		stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

		// Act
		await renderConversationActions();
		await Conversation.conversationActions.openReplyEditor();
		await freddySuggestion.generateResponse();
		assert.ok(freddySuggestion.feedbackBtnIsVisible, 'feedback buttons are visible');

		await freddySuggestion.clickUpvote();

		// Wait for 2 seconds
		await new Promise(resolve => setTimeout(resolve, 2100));

		// After timeout, feedback buttons should be removed
		assert.notOk(freddySuggestion.feedbackBtnIsVisible, 'Feedback buttons removed from DOM');
	});

	test('Should show popover on downvote, submit reason, and remove feedback buttons', async function(assert) {
		this.server.loadFixtures('articles');
		this.freddyRTSService.fromCache = false; // to fetch data from RTS

		stubCurrentAccount({
			...FREDDY_ACCOUNT,
			isResponseSuggesterEnabled: true,
		});
		stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

		// Act
		await render(hbs`<div class="ticket-details-page-wrapper">
			<ModuleTickets::Details::ConversationActions
				@ticketModel={{this.model}}
				@openGrantShareAccessModal = {{this.openGrantShareAccessModal}}
				@updateConversationList = {{this.updateConversationList}} @page="ticket" />
				</div>`);
		await Conversation.conversationActions.openReplyEditor();
		await freddySuggestion.generateResponse();
		assert.ok(freddySuggestion.feedbackBtnIsVisible, 'feedback buttons are visible');

		await freddySuggestion.clickDownvote();
		assert.ok(freddySuggestion.isPopoverVisible, 'Popover is visible after clicking downvote');

		// Check first reason and submit
		await freddySuggestion.clickFeedbackOption();
		await freddySuggestion.clickFeedbackSubmit();

		assert.ok(freddySuggestion.isThankYouBannerVisible, 'Thank you banner is shown');

		// Wait for 2 seconds
		await new Promise(resolve => setTimeout(resolve, 2100));

		assert.notOk(freddySuggestion.feedbackBtnIsVisible, 'Feedback buttons removed from DOM');
	});

	test('Should remove feedback buttons when clicked outside the popover', async function(assert) {
		this.server.loadFixtures('articles');
		this.freddyRTSService.fromCache = false; // to fetch data from RTS

		stubCurrentAccount({
			...FREDDY_ACCOUNT,
			isResponseSuggesterEnabled: true,
		});
		stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

		// Act
		await render(hbs`<div class="ticket-details-page-wrapper">
			<ModuleTickets::Details::ConversationActions
				@ticketModel={{this.model}}
				@openGrantShareAccessModal = {{this.openGrantShareAccessModal}}
				@updateConversationList = {{this.updateConversationList}} @page="ticket" />
				</div>`);
		await Conversation.conversationActions.openReplyEditor();
		await freddySuggestion.generateResponse();
		assert.ok(freddySuggestion.feedbackBtnIsVisible, 'feedback buttons are visible');

		await freddySuggestion.clickDownvote();
		assert.ok(freddySuggestion.isPopoverVisible, 'Popover is visible after clicking downvote');

		await freddySuggestion.clickOutside();

		assert.notOk(freddySuggestion.isThankYouBannerVisible, 'Thank you banner is shown');
		assert.notOk(freddySuggestion.feedbackBtnIsVisible, 'Feedback buttons removed from DOM');
	});

  test('Should show generate resolution button disabled when it is a first response and no relevant information is present', async function (assert) {

	stubCurrentAccount({
	  ...FREDDY_ACCOUNT,
	  isResponseSuggesterEnabled: true
	});
	stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();
	let replyModel = this.store.createRecord('conversation', {});
	this.set('convoCreateSuccessCallback', () => {});
	this.set('uniqueId', this.model.id);
	this.set('replyModel', replyModel);
	this.set('updateReplyDraftData', () => {});

	await render(hbs`<ModuleTickets::Details::ConversationActions::Reply
		  @ticketModel      = {{ this.model }}
		  @updateActionType = {{ this.updateActionType }}
		  @cancelAction     = {{ this.cancelAction }}
		  @focusEditor	    = {{ this.focusEditor}}
		  @convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
		  @uniqueId         = {{this.uniqueId}}
		  @replyModel       = {{this.replyModel}}
		  @updateReplyDraftData = {{this.updateReplyDraftData}}
		  @hasGenerateResponse  = {{true}}
		/>`);

	assert.ok(Conversation.conversationActions.replyEditorExists);
	assert.ok(freddySuggestion.generateResponseButtonIsDisabled.isDisabled, 'The generate reply button is disabled');
  });

  test('Should insert the generated text in the reply editor from RTS, when clicked on Confirm if Resolved ', async function(assert) {

	this.model.status = 4;
	this.freddyRTSService.fromCache = false; // to fetch data from RTS
	stubCurrentAccount(FREDDY_ACCOUNT_WITH_RESPONSE_SUGGESTER);
	stubCurrentUser(REPLY_PRIVILLEGE);

	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();
	await clickTrigger('.writing-assistant-dropdown', '.ember-basic-dropdown-trigger','.writing-assistant-trigger');
	let options = findAll('.ember-power-select-option');
	await click(options[3]);

	assert.ok(Conversation.editorFields.replyEditorText.includes(SAMPLE_SUGGESTION_TEXT), 'summary text inserted in reply editor');
  });

  test('Should display error message banner in case error attribute present in response for More-Reply ', async function(assert) {

	this.freddyRTSService.fromCache = true; // to fetch data from RTS
	const userData = {
	  language: 'es-la',
	};

	stubCurrentAccount(FREDDY_ACCOUNT_WITH_RESPONSE_SUGGESTER);
	stubCurrentUser({
	  ...REPLY_PRIVILLEGE,
	  userData
	});
	this.server.post('/api/_/tickets/:id/reply-suggestion?intent=more_info', {} , HTTP_STATUS_CODES.InternalServerError);
	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	await clickTrigger('.writing-assistant-dropdown', '.ember-basic-dropdown-trigger','.writing-assistant-trigger');
	let options = findAll('.ember-power-select-option');
	await click(options[1]);

	assert.ok(freddySuggestion.generateResponseErrorBanner, 'generate response error visible');
	await freddySuggestion.generateResponseErrorExit();

	assert.notOk(freddySuggestion.generateResponseErrorBanner, 'generate response error visible');
  });

  test('Should display error message banner in case error attribute present in RTS response', async function(assert) {

	this.freddyRTSService.fromCache = false; // to fetch data from RTS
	this.freddyRTSService.hasErrorCodes = true;
	const userData = {
		  language: 'es-la',
		}
	stubCurrentAccount(FREDDY_ACCOUNT_WITH_RESPONSE_SUGGESTER);
	stubCurrentUser({
		  ...REPLY_PRIVILLEGE,
		  userData
		});
	this.server.post('/api/_/tickets/:id/reply-suggestion?intent=more_info', {} , HTTP_STATUS_CODES.InternalServerError);
	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	await clickTrigger('.writing-assistant-dropdown', '.ember-basic-dropdown-trigger','.writing-assistant-trigger');
	let moreInfoOption = findAll('.ember-power-select-option')[1];
	await click(moreInfoOption);

	assert.ok(freddySuggestion.generateResponseErrorBanner, 'generate response error visible');
	await freddySuggestion.generateResponseErrorExit();

	assert.notOk(freddySuggestion.generateResponseErrorBanner, 'generate response error banner will not be visible');
  });

  test('Should filter irrelevant articles from the suggested solutions after generating response in reply suggeter', async function (assert) {
	this.server.loadFixtures('articles');
	this.freddyRTSService.fromCache = true;

	stubCurrentAccount({
	  ...FREDDY_ACCOUNT,
	  isResponseSuggesterEnabled: true,
	});
	stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();
	await freddySuggestion.generateResponse();

	assert.ok(Conversation.editorFields.replyEditorText.includes(SAMPLE_SUGGESTION_TEXT), 'summary text inserted in reply editor');
	assert.notOk(Conversation.editorFields.replyEditorText.includes("Another Article"), 'Irrelevant article is not included');
  });

  test('generate reply button should be enabled, when cache for generated_text is present', async function (assert) {
	this.server.loadFixtures('articles');
	this.freddyRTSService.fromCache = true;

	stubCurrentAccount({
	  ...FREDDY_ACCOUNT,
	  isResponseSuggesterEnabled: true
	});
	stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();
	await renderConversationActionReply.bind(this);

	assert.ok(Conversation.conversationActions.replyEditorExists);
	assert.ok(freddySuggestion.generateResponseButtonExists, 'Freddy response suggestor button visible');
	await freddySuggestion.generateResponse();
	assert.ok(Conversation.editorFields.replyEditorText.includes("Test Article"), 'Article is included');
  });

	test('Should show feedback buttons after response when cache for generated_text is present', async function (assert) {
	this.server.loadFixtures('articles');
	this.freddyRTSService.fromCache = true;

	stubCurrentAccount({
	  ...FREDDY_ACCOUNT,
	  isResponseSuggesterEnabled: true
	});
	stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();
	await renderConversationActionReply.bind(this);

	assert.ok(Conversation.conversationActions.replyEditorExists);
	assert.ok(freddySuggestion.generateResponseButtonExists, 'Freddy response suggestor button visible');
	await freddySuggestion.generateResponse();
	assert.ok(freddySuggestion.feedbackBtnIsVisible, 'feedback buttons are visible');
  });

  test('generate reply should be disabled, if response from RTS is null', async function (assert) {

	this.server.loadFixtures('articles');
	this.freddyRTSService.fromCache = false;
	this.freddyRTSService.hasErrors = true;

	stubCurrentAccount({
	  ...FREDDY_ACCOUNT,
	  isResponseSuggesterEnabled: true
	});
	stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

	// Act
	this.server.get('/api/_/tickets/:id/reply-template', async (schema, request) => {
	  const res = A(replyTemplates).find(
		(x) => x.reply_template.id === +request.params.id);
	  if (res?.reply_template) {
		res.reply_template.generated_freddy_response = null;
	  }
	  return res;
	});
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();

	await renderConversationActionReply.bind(this);

	assert.ok(Conversation.conversationActions.replyEditorExists);
	assert.ok(freddySuggestion.generateResponseButtonExists, 'Freddy response suggestor button visible');
	assert.ok(freddySuggestion.generateResponseButtonIsDisabled.isDisabled, 'The generate reply button is disabled');
  });

  test('should insert template, signature and quoted content in reply editor', async function(assert) {

	stubCurrentUser(REPLY_PRIVILLEGE);
	stubCurrentAccount();

	// Act
	this.server.get('/api/_/tickets/:id/reply-template', async () => ({
	  meta: { signature: "<p>Thank you<br></p>" },
	  reply_template: {
		template: "<p>Hi Andrea,<br><br>Ticket: https://localhost.freshservice-dev.com/helpdesk/tickets/375<br></p>",
		quoted_text: "<div class=\"freshdesk_quote\">\n<blockquote class=\"freshdesk_quote\">On Mon, 21 Oct 12:59 PM\n<div>"
	  }
	}));
	await renderConversationActions();

	await Conversation.conversationActions.openReplyEditor();

	let replyModel = this.store.createRecord('conversation', {});
	this.set('convoCreateSuccessCallback', () => {});
	this.set('uniqueId', this.model.id);
	this.set('replyModel', replyModel);
	this.set('updateReplyDraftData', () => {});

	await render(hbs`<ModuleTickets::Details::ConversationActions::Reply
		  @ticketModel      = {{ this.model }}
		  @updateActionType = {{ this.updateActionType }}
		  @cancelAction     = {{ this.cancelAction }}
		  @focusEditor	    = {{ this.focusEditor}}
		  @convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
		  @uniqueId         = {{this.uniqueId}}
		  @replyModel       = {{this.replyModel}}
		  @updateReplyDraftData = {{this.updateReplyDraftData}}
		/>`);
	await Conversation.insertQuotetextButtonClick();
	assert.ok(Conversation.conversationActions.replyEditorExists);
  });

  test('Should fetch content in selected language when freddy translation is not enabled', async function (assert) {
	this.server.loadFixtures('articles');
	this.freddyRTSService.fromCache = true;

	stubCurrentAccount({
	  ...FREDDY_ACCOUNT,
	  isResponseSuggesterEnabled: true,
	  features: ['predictive_intelligence'],
	  temp_features: ['response_suggester'],
	  hasFreddyConfig: () => false,
	  language: 'en',
	  secondaryLanguages: ['fr', 'zh-CN', 'nl']
	});
	stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);

	// Act
	await renderConversationActions();
	await Conversation.conversationActions.openReplyEditor();
	await freddySuggestion.generateResponse();

	await clickTrigger('.language-selection-dropdown');
	let languageSelected = findAll('.ember-power-select-option')[1];
	await click(languageSelected);

	assert.notOk(freddySuggestion.generateResponseButtonIsDisabled.isDisabled, 'The generate reply button is enabled');
	await freddySuggestion.generateResponse();
	assert.ok(Conversation.editorFields.replyEditorText.includes("voorbeeld gegenereerde tekst"), 'Content translated');
  });

	test('Should track analytics with response_used true when responseSuggested is true on reply submit', async function (assert) {
		let trsAnalyticsTracked = false;
	
		// Mock userpilot.track to capture the analytics call
		const originalUserpilot = window.userpilot;
		window.userpilot = {
			track: this.sinon.spy((eventName, options) => {
				if (eventName === 'trs-funnel-tracker' && options.response_used === true) {
					trsAnalyticsTracked = true;
				}
			})
		};
	
		stubCurrentAccount(FREDDY_ACCOUNT);
		stubCurrentUser(REPLY_PRIVILLEGE);
	
		this.server.post('/api/_/tickets/:id/reply', () => {
			return { conversation: { id: 9 } };
		});
	
		// Create reply model with responseSuggested set to true
		let replyModel = this.store.createRecord('conversation', {
			responseSuggested: true
		});
		this.set('convoCreateSuccessCallback', () => {});
		this.set('uniqueId', this.model.id);
		this.set('replyModel', replyModel);
		this.set('updateReplyDraftData', () => {});
	
		await render(hbs`<ModuleTickets::Details::ConversationActions::Reply
				@ticketModel      = {{ this.model }}
				@updateActionType = {{ this.updateActionType }}
				@cancelAction     = {{ this.cancelAction }}
				@focusEditor	    = {{ this.focusEditor}}
				@convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
				@uniqueId         = {{this.uniqueId}}
				@replyModel       = {{this.replyModel}}
				@updateReplyDraftData = {{this.updateReplyDraftData}}
			/>`);
	
		// Add content to the editor
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'Test reply content');
		await settled();
	
		// Submit the reply
		await Conversation.editorFields.noteEditorSend();
	
		assert.ok(trsAnalyticsTracked, 'trackInAnalytics called with response_used: true when responseSuggested is true');
	
		// Restore original userpilot
		window.userpilot = originalUserpilot;
	});

	module('Integration | Component | module-tickets/details/conversation-actions/reply-using-ai-convobar', function (hooks) {
		const RTS_STRING = 'Test string from RTS';
		let RTS_CALL_COUNT;
		class ReplUsingAiRtsService extends Service {
			subscribeFreddyChannel(_callback, messageHandler) {		
				RTS_CALL_COUNT++;
				messageHandler({ msg: `{ "generated_text":"${RTS_STRING}" }` });
				_callback();
			}
			unSubscribeFreddyChannel(callback) { callback?.();}
		}

		hooks.beforeEach(function () {
			stubCurrentAccount({
				...FREDDY_ACCOUNT,
				isResponseSuggesterEnabled: true,
				features: ['predictive_intelligence'],
				temp_features: ['mee_reply_using_ai'],
				hasFreddyConfig: () => false,
				language: 'en',
				secondaryLanguages: ['fr', 'zh-CN', 'nl'],
			});
			stubCurrentUser(REPLY_SUGGESTER_PRIVILLEGE);
			RTS_CALL_COUNT = 0;

			this.server.get('/api/_/tickets/:id/freddy-suggestions', async () => ({
				articles: [{ id: 1234, title: 'Test article', url: 'test-article', is_published: true}],
				meta: {target_lang: 'en'},
				filtered_articles: { agent: [{ id: 1234}], requester: [{ id: 1234}] },
				groups: [{ id: 4567, title: 'Test group' }]
			}));

			this.owner.unregister("service:sockets.ticket-details-freddy-rts");
			this.owner.register("service:sockets.ticket-details-freddy-rts", ReplUsingAiRtsService);
		});

		test('should render reply using ai in the convo bar', async function (assert) {
			await renderConversationActions();
			assert.ok(ReplyUsingAi.button.visible, 'Reply using AI button visible');
		});

		test('should disable follow up option if reply-template api returns follow_up as false & converse', async function (assert) {
			this.server.get('/api/_/tickets/:id/reply-ai/options', async () => ({ follow_up: false }));
			
			await renderConversationActions();
			await ReplyUsingAi.button.click();
			assert.ok(ReplyUsingAi.dropdown.options.followUp.isDisabled, 'Follow up option should be disabled');

			this.server.get('/api/_/tickets/:id/reply-ai/options', async () => ({ follow_up: true }));
			
			await renderConversationActions();
			await ReplyUsingAi.button.click();
			assert.notOk(ReplyUsingAi.dropdown.options.followUp.isDisabled, 'Follow up option should be enabled');
		});

		test('should disable suggest resolution steps option if reply-meta api returns response_suggested as true', async function (assert) {
			this.server.get('/api/_/tickets/:id/reply-ai/options', async () => ({ response_suggested: true }));

			await renderConversationActions();
			await ReplyUsingAi.button.click();
			assert.ok(ReplyUsingAi.dropdown.options.suggestSteps.isDisabled, 'Suggest resolution steps option should be disabled');
		});

		test('should hit suggest resolution rts api on dropdown open if reply-meta has no response already suggested', async function (assert) {
			this.server.get('/api/_/tickets/:id/reply-ai/options', async () => ({ response_suggested: false }));
			this.server.post('/api/_/tickets/:id/generate-article-summary', () => ({ success: true }));
	
			await renderConversationActions();
			await ReplyUsingAi.button.click();
			await ReplyUsingAi.dropdown.options.suggestSteps.click();
	
			assert.strictEqual(RTS_CALL_COUNT, 1, 'RTS should be called when response is not already suggested');
			assert.ok(Conversation.editorFields.replyEditorText.includes(RTS_STRING), 'Fetched response is inserted');
		});

		test('should disable suggest resolution steps option if there are no relevant articles to the ticket', async function (assert) {
			this.server.get('/api/_/tickets/:id/reply-ai/options', async () => ({ response_suggested: false }));
			this.server.post('/api/_/tickets/:id/generate-article-summary', () => ({ success: true }));
			this.server.get('/api/_/tickets/:id/freddy-suggestions', async () => ({ articles: [], groups: [] }));

			await renderConversationActions();
			await waitFor('.reply-using-ai .ember-basic-dropdown-trigger');
			await basicDropdownClickTrigger('.reply-using-ai');
			assert.ok(ReplyUsingAi.dropdown.options.suggestSteps.isDisabled, 'Suggest resolution steps option should be disabled');
		});

		test('should open the editor and hit other response rts api on other dropdown option click', async function (assert) {
			this.server.get('/api/_/tickets/:id/reply-ai/options', async () => ({ response_suggested: true }));
			this.server.post('/api/_/tickets/:id/reply-suggestion?intent=more_info', {} , { success: true });

			await renderConversationActions();
			await ReplyUsingAi.button.click();
			await ReplyUsingAi.dropdown.options.acknowledge.click();

			assert.strictEqual(RTS_CALL_COUNT, 1, 'RTS should be called on each other option click');
			assert.ok(Conversation.editorFields.replyEditorText.includes(RTS_STRING), 'Fetched response is inserted');
		});

		test('should disable suggest resolution steps option if error thrown in meta options or article-summary', async function (assert) {
			this.server.get('/api/_/tickets/:id/reply-ai/options', async () => ({ }), 500);
			this.server.post('/api/_/tickets/:id/generate-article-summary', () => ({ success: true }));

			await renderConversationActions();
			await ReplyUsingAi.button.click();
			assert.ok(ReplyUsingAi.dropdown.options.suggestSteps.isDisabled, 'Suggest resolution steps option should be disabled');
		});

		module('Integration | Component | module-tickets/details/conversation-actions/reply-using-ai/metrics', function () {
			test('should call metrics api when component initializes with TRS enabled', async function(assert) {			
				let metricsRequestMade = false;
				this.server.post('/api/_/metrics/response_suggester/click', () => {
					metricsRequestMade = true;
					return null;
				});
				
				await renderConversationActions();
				
				assert.true(metricsRequestMade, 'metrics request made on page load');
			});
	
			test('should call metrics api when any reply using ai dropdown is opened with correct payload', async function(assert) {
				let metricsRequestMade = false;
				let metricsPayload = null;
				
				this.server.post('/api/_/metrics/response_suggester/click', (schema, request) => {
					const payload = JSON.parse(request.requestBody);
	
					if (payload.metric_type === 'reply_using_ai_button_click') {
						metricsRequestMade = true;
						metricsPayload = payload;
					}
				});
	
				/** Outer button open metric, with suggestions & articles */
				await renderConversationActions();
				await ReplyUsingAi.button.click();
				
				assert.ok(metricsRequestMade, 'metrics API request made on outer trs button click');
				assert.equal(metricsPayload.metric_type, 'reply_using_ai_button_click', 'metric_type should be reply_using_ai_button_click');
				assert.equal(metricsPayload.source, TRS_SOURCES.OUTER_BUTTON, 'source should be reply_using_ai');
				assert.true(metricsPayload.suggested_articles, 'suggested_articles should be true when articles available');
				assert.true(metricsPayload.suggested_groups, 'suggested_groups should be true when groups available');
	
				/** Inner button open metric, with suggestions & articles */
				metricsRequestMade = false;
				metricsPayload = null;
				this.server.get('/api/_/tickets/:id/reply-template', async () => ({ reply_template: { response_suggested: false }, meta: {} }));
				
				await Conversation.conversationActions.openReplyEditor();
				await ReplyUsingAi.blueBarButton.click();
				
				assert.ok(metricsRequestMade, 'metrics API request made on inner trs button click');
				assert.equal(metricsPayload.source, TRS_SOURCES.INNER_BUTTON, 'source should be after_reply_click');
				assert.true(metricsPayload.suggested_articles, 'suggested_articles should be true when articles available');
				assert.true(metricsPayload.suggested_groups, 'suggested_groups should be true when groups available');
	
				/** Outer button open metric, with suggestions & articles */
				metricsRequestMade = false;
				metricsPayload = null;
				this.server.get('/api/_/tickets/:id/freddy-suggestions', async () => ({
					articles: [],
					meta: {target_lang: 'en'},
					filtered_articles: { agent: [], requester: [] },
					groups: []
				}));
				
				await renderConversationActions();
				await ReplyUsingAi.button.click();
	
				assert.ok(metricsRequestMade, 'metrics API request made on outer trs button click with no suggestions');
				assert.false(metricsPayload.suggested_articles, 'suggested_articles should be false when no articles');
				assert.false(metricsPayload.suggested_groups, 'suggested_groups should be false when no groups');
			});
	
			test('should log metrics when Suggest Resolution Steps option is clicked', async function(assert) {
				let metricsRequestMade = false;
				let metricsPayload = null;
	
				this.server.get('/api/_/tickets/:id/reply-ai/options', async () => ({ response_suggested: false, first_response: true }));
				this.server.post('/api/_/tickets/:id/generate-article-summary', () => ({ success: true }));
				this.server.post('/api/_/metrics/response_suggester/click', (schema, request) => {
					const payload = JSON.parse(request.requestBody);
					if (payload.metric_type === 'trs_dropdown_clicked' && payload.source === TRS_SOURCES.OUTER_BUTTON) {
						metricsRequestMade = true;
						metricsPayload = payload;
					}
				});
				
				/** Outer button suggest steps click */
				await renderConversationActions();
				await ReplyUsingAi.button.click();
				await ReplyUsingAi.dropdown.options.suggestSteps.click();
				
				assert.ok(metricsRequestMade, 'metrics API request made on Suggest Resolution Steps option click');
				assert.equal(metricsPayload.source, TRS_SOURCES.OUTER_BUTTON, 'source should be OUTER_BUTTON');	
				assert.equal(metricsPayload.metric_type, 'trs_dropdown_clicked', 'metric_type should be trs_dropdown_clicked');
				assert.equal(metricsPayload.intent, 'suggest_resolution_steps', 'intent should be suggest_resolution_steps');
			});
	
			test('should log metrics when Other option is clicked', async function(assert) {
				let metricsRequestMade = false;
				let metricsPayload = null;
	
				this.server.get('/api/_/tickets/:id/reply-ai/options', async () => ({ response_suggested: false, first_response: true }));
				this.server.post('/api/_/tickets/:id/reply-suggestion?intent=acknowledge', () => ({ success: true }));
				this.server.post('/api/_/metrics/response_suggester/click', (schema, request) => {
					const payload = JSON.parse(request.requestBody);
					if (payload.metric_type === 'trs_dropdown_clicked' && payload.source === TRS_SOURCES.OUTER_BUTTON) {
						metricsRequestMade = true;
						metricsPayload = payload;
					}
				});
				
				/** Outer button acknowledge click */
				await renderConversationActions();
				await ReplyUsingAi.button.click();
				await ReplyUsingAi.dropdown.options.acknowledge.click();
				
				assert.ok(metricsRequestMade, 'metrics API request made on Acknowledge option click');
				assert.equal(metricsPayload.metric_type, 'trs_dropdown_clicked', 'metric_type should be trs_dropdown_clicked');
				assert.equal(metricsPayload.source, TRS_SOURCES.OUTER_BUTTON, 'source should be OUTER_BUTTON');
				assert.equal(metricsPayload.intent, 'acknowledgement', 'intent should be acknowledgement');
			});

			test('should log metrics when Send action is clicked', async function(assert) {
				let metricsRequestMade = false;
				let metricsPayload = null;

				this.server.post('/api/_/tickets/:id/reply', () => {
					return { conversation: { id: 9 } };
				});
				this.server.post('/api/_/metrics/response_suggester/click', (schema, request) => {
					const payload = JSON.parse(request.requestBody);
					if (payload.metric_type === 'ticket_reply_sent') {
						metricsRequestMade = true;
						metricsPayload = payload;
					}
				});

				await renderConversationActions();
				await Conversation.conversationActions.openReplyEditor();
				await triggerEvent(SELECTORS.REPLY.FROALA_EDITIOR_FR_ELEMENT, 'paste', { clipboardData: { types: ['text/html'], getData: () => "<div>Copied text</div>" } });
				await Conversation.editorFields.noteEditorSend();

				assert.ok(metricsRequestMade, 'metrics API request made on Send action click');
				assert.notOk(metricsPayload.reply_opened_using_ai, 'Reply not opened using AI');
				assert.ok(metricsPayload.resolved_in, 'Resolved in should be calculated');
				assert.ok(metricsPayload.sent_at, 'Sent time should be calculated');
			});
		});
	});
});

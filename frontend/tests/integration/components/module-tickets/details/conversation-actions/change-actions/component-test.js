import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import Conversation from 'freshservice/tests/pages/components/module-tickets/conversation';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Integration | Component | module-tickets/details/conversation-actions/change-actions', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
	setupFroalaEditor(hooks);

  hooks.beforeEach(async function(){
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures("tickets");
    this.server.loadFixtures("users");
    this.server.loadFixtures("emailConfigs");

    const mockTicket = await this.store.findRecord('ticket', 375);
    this.set('model', mockTicket);
    this.set('updateActionType', () => {});
    this.set('focusEditor', () => {});
    this.set('cancelAction', () => {});
    this.set('updateReplyDraftData', () => {});
  });

  test('should open forward editor on clicking forward option from change action dropdown in the editor', async function(assert) {
    let currentUserPrivilege = {
      scoped_privileges: { 0: ["manage_tickets", "forward_ticket"], 1: [], 2: [], 3: [] },
      privileges: ["manage_tickets", "forward_ticket"]
    };
    stubCurrentUser(currentUserPrivilege);
    stubCurrentAccount();

    // Open reply editor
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

    // click change actions
    await Conversation.editorFields.clickChangeActionsDropdown();

    // select forward option from the dropdown
    await Conversation.conversationActions.triggerForwardEditor();

    let forwardModel = this.store.createRecord('conversation', {})
    this.set('convoCreateSuccessCallback', () => {});
    this.set('forwardModel', forwardModel);

    await render(hbs`<ModuleTickets::Details::ConversationActions::Forward
          @ticketModel              = {{ this.model }}
          @updateActionType         = {{ this.updateActionType }}
          @cancelAction             = {{ this.cancelAction }}
          @focusEditor	            = {{ this.focusEditor}}
          @convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
          @uniqueId					= {{this.uniqueId}}
          @forwardModel				= {{this.forwardModel}} />`);

    assert.ok(Conversation.conversationActions.forwardEditorExists, 'forward editor should be shown');
    assert.notOk(Conversation.conversationActions.replyEditorExists, 'Reply editor shouldnt be rendered once forward action is triggered');
  });

  test('should not show reply optons if user does not have reply ticket privilege', async function(assert) {

    let currentUserPrivilege = {
      scoped_privileges: { 0: ["manage_tickets", "reply_ticket"], 1: [], 2: [], 3: [] },
      privileges: ["manage_tickets", "reply_ticket"]
    };
    stubCurrentUser(currentUserPrivilege);
    stubCurrentAccount();

    let noteModel = this.store.createRecord('conversation', {});
    let uniqueId = this.model.id;
    this.set('convoCreateSuccessCallback', () => {});
    this.set('noteModel', noteModel);
    this.set('uniqueId', uniqueId);

    await render(hbs`<ModuleTickets::Details::ConversationActions::Note
          @ticketModel              = {{ this.model }}
          @updateActionType         = {{ this.updateActionType }}
          @cancelAction             = {{ this.cancelAction }}
          @focusEditor	            = {{ this.focusEditor}}
          @convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
          @uniqueId					  = {{this.uniqueId}}
          @noteModel					= {{this.noteModel}} />`);

    // click change actions
    await Conversation.editorFields.clickChangeActionsDropdown();

    assert.ok(Conversation.conversationActions.replyOptionExists);
    assert.notOk(Conversation.conversationActions.forwardOptionExists);
    assert.ok(Conversation.conversationActions.addNoteOptionExists);
  });

});

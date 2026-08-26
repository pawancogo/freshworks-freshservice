import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | module-tickets/details/conversations', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach (() => {
    stubCurrentAccount();
    stubCurrentUser();
  })
  
  test('Conversation is reloaded, upon refreshConversations event', async function(assert) {
    /**
     * 1. Assertion during component load.
     * 2. Assertion triggered by a pubsub callback. 
     */
    assert.expect(2);
    this.server.get('/api/_/tickets/:id/conversations', () => {
      assert.ok(true, 'Callback executed');
      return { "conversations": [], "meta": { "count": 0 } };
    })
		this.store = this.owner.lookup('service:store');
    this.setProperties({
      ticketModel: this.store.createRecord('ticket'),
      conversationsCallback: () => {},
      recentlyCreatedConversation: null,
      closureRuleNavigation: () => {},
      chatApiContext: undefined,
      currentTab: {
        componentName: "module-tickets/details/details-tab-content",
        name: "details",
        order: 1,
        render: false,
        paneContext: null
      },
      openGrantShareAccessModal: () => {},
      fetchTicketConversationsTask: { perform: () => assert.ok(true)}
    })
    await render(hbs`<ModuleTickets::Details::Conversations
      @ticketModel={{this.ticketModel}}
      @conversationsCallback={{this.conversationsCallback}}
      @recentlyCreatedConversation={{null}}
      @sourceLocation = "ticketDetailsConversationList"
      @closureRuleNavigation = {{@additionalOps.closureRuleNavigation}}
      @chatApiContext = {{this.chatApiContext}}
      @currentTab 		= {{this.currentTab}}
      @openGrantShareAccessModal = {{this.openGrantShareAccessModal}}
      fetchTicketConversationsTask={{this.fetchTicketConversationsTask}}
    />`);

    const pubsub = this.owner.lookup('service:pubsub');
    pubsub.trigger('ticketDetails-refreshConversations--pubsubEvent');
  });
});



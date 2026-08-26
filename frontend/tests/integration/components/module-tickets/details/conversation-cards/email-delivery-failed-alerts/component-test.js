import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';

import Conversation from 'freshservice/tests/pages/components/module-tickets/conversation';

module('Integration | Component | /module-tickets/details/conversation-cards/email-delivery-failed-alerts', function (hooks) {
	setupRenderingTest(hooks);

	hooks.beforeEach(async function () {
		this.set('ticketModel', { id: 123 });
  });

	test('it should not open modal when api fails', async function (assert) {
		await render(hbs`<ModuleTickets::Details::ConversationCards::EmailDeliveryFailedAlert
			@ticketModel = {{this.ticketModel}}
			@class = "notification-card--email-delivery-failed"
			@alertTitle = {{t "fs.common.email_notification_failed_status"}}
		/>`);
		await Conversation.openEmailFailuresList[0].click();
		assert.equal(Conversation.emailFailureCards.length, 0, 'Modal not rendered');
	});

});

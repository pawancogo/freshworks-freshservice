import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Integration | Component | app-components | module-tickets/details/apps/conversation', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function(){
		const store = this.owner.lookup('service:store');
		this.conversations = await store.query('ticket-freshdesk-conversation', {id: 12});
	});

	// #1
	test('Should render integrated-app-freshdesk conversation Component', async function(assert) {
		this.conversation = this.conversations.objectAt(0);
		await render(hbs`<ModuleTickets::Details::Apps::Conversation @conversation={{this.conversation}} />`);
		assert.equal(this.element.querySelector('.user').textContent.trim(), 'Freshservice User', 'Conversation requester name matches');
	});

	// #2
	test('Should render integrated-app-freshdesk conversation without attachments', async function(assert) {
		this.conversation = this.conversations.objectAt(0);
		await render(hbs`<ModuleTickets::Details::Apps::Conversation @conversation={{this.conversation}} />`);
		assert.dom('.conversation-attachments').doesNotExist("Conversation Attachments - does not exists");
	});

	// #3
	test('Should render integrated-app-freshdesk conversation with attachments', async function(assert) {
		this.conversation = this.conversations.objectAt(1);
		await render(hbs`<ModuleTickets::Details::Apps::Conversation @conversation={{this.conversation}} />`);
		assert.dom('.conversation-attachments').exists({count: 1}, "Conversation Attachments - exists");
		assert.equal(this.element.querySelector('.conversation-attachments .attachment .file-name').textContent.trim(), 'Screenshot 2021-08-23 11.12.49 AM.png', 'Conversation attachment name matches');
		assert.equal(this.element.querySelector('.conversation-attachments .attachment .file').href, this.conversation.attachments[0].attachment_url, 'Conversation attachment link matches');
	});
});

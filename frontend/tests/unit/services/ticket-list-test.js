import { module, test, skip } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { triggerKeyDown } from 'ember-keyboard';
import  { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

module('Unit | Service | keyboard-shortcuts.ticket-list', function (hooks) {
	setupTest(hooks);

	let ticketListShortcuts;

	hooks.beforeEach(function () {
		stubCurrentUser(PLAY_GOD_USER);

		const TicketListShortcutsService = this.owner.factoryFor('service:keyboard-shortcuts.ticket-list');
		ticketListShortcuts = TicketListShortcutsService.create();
	});

	test('keyboard should activate based on shortcuts enabled', function (assert) {
		assert.equal(ticketListShortcuts.keyboardActivated, true, 'keyboardActivated is true when shortcuts is enabled');
	});

	test('set the context', function (assert) {
		ticketListShortcuts.context = '100';
		assert.equal(ticketListShortcuts._context, '100', 'Setting test data as context works');
	});

	test('set the ticket as spam', function (assert) {
		let spy = sinon.spy();
		ticketListShortcuts.context = { spamTicket: spy };
		triggerKeyDown('!');
		assert.ok(spy.calledOnce, 'spamTicket method is called in the service when "!" key is triggered');
	});

	test('close the ticket', function (assert) {
		let spy = sinon.spy();
		ticketListShortcuts.context = { closeTicket: spy };
		triggerKeyDown('~');
		assert.ok(spy.calledOnce, 'closeTicket method is called when "~" key is triggered');
	});

	skip('skip the notification', function (assert) {
		let spy = sinon.spy();
		ticketListShortcuts.context = { closeTicketWithoutNotification: spy };
		triggerKeyDown('Alt+~');
		assert.ok(spy.calledOnce, 'closeTicketWithoutNotification method is called when "Alt+~" key is triggered');
	});

	test('reply a ticket', function (assert) {
		let spy = sinon.spy();
		ticketListShortcuts.context = { replyTicket: spy };
		triggerKeyDown('r');
		assert.ok(spy.calledOnce, 'replyTicket method is called when "r" key is triggered');
	});

	test('forward a ticket', function (assert) {
		let spy = sinon.spy();
		ticketListShortcuts.context = { forwardTicket: spy };
		triggerKeyDown('f');
		assert.ok(spy.calledOnce, 'forwardTicket method is called when "f" key is triggered');
	});
});

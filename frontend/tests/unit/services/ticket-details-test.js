import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { triggerKeyDown } from 'ember-keyboard';

module('Unit | Service | keyboard-shortcuts.ticket-details', function (hooks) {
	setupTest(hooks);

	let currentUser;
	let service;

	hooks.beforeEach(function () {
		currentUser = this.owner.lookup('service:current-user');
		currentUser.preferences = { shortcuts_enabled: true };

		const TicketDetailsShortcutsService = this.owner.factoryFor('service:keyboard-shortcuts.ticket-details');
		service = TicketDetailsShortcutsService.create();
	});

	test('keyboard should activate based on shortcuts enabled', function (assert) {
		assert.true(service.keyboardActivated, 'keyboardActivated is true when shortcuts is enabled');
	});

	test('it should expand conversations, on press "]"', function (assert) {
		let spy = sinon.spy();
		service.context = { loadMoreConversations: spy };
		triggerKeyDown(']');
		assert.ok(spy.calledOnce, 'loadMoreConversations method is called in the service when "]" key is triggered');
	});

	test('it should open properties, on press "p"', function (assert) {
		let spy = sinon.spy();
		service.context = { focusProperties: spy };
		triggerKeyDown('p');
		assert.ok(spy.calledOnce, 'focusProperties method is called in the service when "p" key is triggered');
	});

	test('it should open scenario model, on press "]"', function (assert) {
		let spy = sinon.spy();
		service.context = { openScenarioModel: spy };
		triggerKeyDown('s');
		assert.ok(spy.calledOnce, 'openScenarioModel method is called in the service when "]" key is triggered');
	});

	test('it should open note editor, on press "n"', function (assert) {
		let spy = sinon.spy();
		service.context = { addNote: spy };
		triggerKeyDown('n');
		assert.ok(spy.calledOnce, 'addNote method is called in the service when "n" key is triggered');
	});

	test('it should open reply editor, on press "r"', function (assert) {
		let spy = sinon.spy();
		service.context = { replyTicket: spy };
		triggerKeyDown('r');
		assert.ok(spy.calledOnce, 'replyTicket method is called in the service when "r" key is triggered');
	});

	test('it should open forward editor, on press "f"', function (assert) {
		let spy = sinon.spy();
		service.context = { forwardTicket: spy };
		triggerKeyDown('f');
		assert.ok(spy.calledOnce, 'forwardTicket method is called in the service when "f" key is triggered');
	});

	test('it should toggle watcher, on press "w"', function (assert) {
		let spy = sinon.spy();
		service.context = { toggleWatcher: spy };
		triggerKeyDown('w');
		assert.ok(spy.calledOnce, 'toggleWatcher method is called in the service when "w" key is triggered');
	});

	test('it should call pickupEntity on press "@"', function (assert) {
		let spy = sinon.spy();
		service.context = { pickupEntity: spy };
		triggerKeyDown('@');
		assert.ok(spy.calledOnce, 'pickupEntity is invoked when "@" shortcut is used');
	});
});

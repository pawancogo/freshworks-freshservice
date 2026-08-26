import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { triggerKeyDown } from 'ember-keyboard';

module('Unit | Service | keyboard-shortcuts.tpcr-list-shortcuts', function (hooks) {
	setupTest(hooks);

	let currentUser;
	let tpcrListShortcuts;

	hooks.beforeEach(function () {
		currentUser = this.owner.lookup('service:current-user');
		currentUser.preferences = { shortcuts_enabled: true };

		let router = this.owner.lookup("router:main");
		router.currentRouteName = 'tickets.view.show';
		router.setupRouter();

		const TPCRListShortcutsService = this.owner.factoryFor('service:keyboard-shortcuts.tpcr-list');
		tpcrListShortcuts = TPCRListShortcutsService.create();
	});

	hooks.after(function () {
		this.owner.destroy('service:current-user');
	});

	test('keyboard should activate based on shortcuts enabled', function (assert) {
		assert.equal(tpcrListShortcuts.keyboardActivated, true, 'keyboardActivated is true when shortcuts is enabled');
	});

	test('set the context', function (assert) {
		tpcrListShortcuts.setModuleContext('tickets', '100');
		assert.equal(tpcrListShortcuts._context['tickets'], '100', 'Setting test data as context works');
	});

	test('on keypress of n(note)', function (assert) {
		let spy = sinon.spy();
		tpcrListShortcuts.setModuleContext('tickets', { addNote: spy });
		triggerKeyDown('n');
		assert.ok(spy.calledOnce, 'addNote method is called in the service when "n" key is triggered');
	});

	test('on keypress of t(task)', function (assert) {
		let spy = sinon.spy();
		tpcrListShortcuts.setModuleContext('tickets', { addTask: spy });
		triggerKeyDown('t');
		assert.ok(spy.calledOnce, 'addTask method is called in the service when "t" key is triggered');
	});

	test('on keypress of #(delete)', function (assert) {
		let spy = sinon.spy();
		tpcrListShortcuts.setModuleContext('tickets', { deleteEntity: spy });
		triggerKeyDown('#');
		assert.ok(spy.calledOnce, 'deleteEntity method is called in the service when "#" key is triggered');
	});

	test('on keypress of @(pickup)', function (assert) {
		let spy = sinon.spy();
		tpcrListShortcuts.setModuleContext('tickets', { pickupEntity: spy });
		triggerKeyDown('@');
		assert.ok(spy.calledOnce, 'pickupEntity method is called in the service when "@" key is triggered');
	});
});

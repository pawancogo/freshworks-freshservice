import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { triggerKeyDown } from 'ember-keyboard';

module('Unit | Service | keyboard-shortcuts.table-shortcuts', function (hooks) {
	setupTest(hooks);

	let currentUser;
	let tableShortcuts;

	hooks.beforeEach(function () {
		currentUser = this.owner.lookup('service:current-user');
		currentUser.preferences = { shortcuts_enabled: true };

		const TableShortcutsService = this.owner.factoryFor('service:keyboard-shortcuts.table-shortcuts');
		tableShortcuts = TableShortcutsService.create();
	});

	test('keyboard should activate based on shortcuts enabled', function (assert) {
		assert.equal(tableShortcuts.keyboardActivated, true, 'keyboardActivated is true when shortcuts is enabled');
	});

	test('set the context', function (assert) {
		tableShortcuts.context = '100';
		assert.equal(tableShortcuts._context, '100', 'Setting test data as context works');
	});

	test('on keypress of Alt+left(Prev Page)', function (assert) {
		let spy = sinon.spy();
		tableShortcuts.context = { prevPage: spy };
		triggerKeyDown('Alt+ArrowLeft');
		assert.ok(spy.calledOnce, 'prevPage method is called in the service when "Alt+ArrowLeft" is triggered');
	});

	test('on keypress of Alt+right(next Page)', function (assert) {
		let spy = sinon.spy();
		tableShortcuts.context = { nextPage: spy };
		triggerKeyDown('Alt+ArrowRight');
		assert.ok(spy.calledOnce, 'nextPage method is called in the service when "Alt+ArrowRight" key is triggered');
	});

	test('on keypress of ArrowUp/K(prev ticket)', function (assert) {
		let spy = sinon.spy();
		tableShortcuts.context = { prevRow: spy };
		triggerKeyDown('k');
		assert.ok(spy.calledOnce, 'prevRow method is called in the service when "j" key is triggered');
	});

	test('on keypress of ArrowDown/j(next ticket)', function (assert) {
		let spy = sinon.spy();
		tableShortcuts.context = { nextRow: spy };
		triggerKeyDown('j');
		assert.ok(spy.calledOnce, 'nextRow method is called in the service when "k" key is triggered');
	});

	test('on keypress of return(active)', function (assert) {
		let spy = sinon.spy();
		tableShortcuts.context = { viewActiveRow: spy };
		triggerKeyDown('Enter');
		assert.ok(spy.calledOnce, 'viewActiveRow method is called in the service when "Enter" key is triggered');
	});

	test('on keypress of x(select)', function (assert) {
		let spy = sinon.spy();
		tableShortcuts.context = { selectARow: spy };
		triggerKeyDown('x');
		assert.ok(spy.calledOnce, 'selectARow method is called in the service when "x" key is triggered');
	});

	test('on keypress of Shift+x(Select All)', function (assert) {
		let spy = sinon.spy();
		tableShortcuts.context = { selectAllRow: spy };
		triggerKeyDown('shift+X');
		assert.ok(spy.calledOnce, 'selectAllRow method is called in the service when "Shift+X" key is triggered');
	});
});

import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { set } from '@ember/object';
import { MOCK_USER_DATA } from 'freshservice/tests/data/mock-user'

module('Unit | Service | gateway', function(hooks) {
  setupTest(hooks);

	hooks.beforeEach(function () {
		this.gatewayService = this.owner.lookup('service:gateway');
	});

  test('it exists', function(assert) {
    assert.ok(this.gatewayService);
  });

	test('it sets keyboard shortcuts state', function(assert) {
    this.userService = this.owner.lookup('service:current-user');
		set(this.userService, 'userData', { ...this.userService.userData, ...MOCK_USER_DATA });

    assert.true(this.userService.preferences.shortcuts_enabled, 'Shortcuts initially enabled');

    this.gatewayService.setKeyboardShortcutsState(false);

    assert.false(this.userService.preferences.shortcuts_enabled, 'Shortcuts disabled');
  });

  test('refreshComponent is tracked and defaults to true', function(assert) {
    assert.true(this.gatewayService.refreshComponent, 'refreshComponent is true by default');
  });
});

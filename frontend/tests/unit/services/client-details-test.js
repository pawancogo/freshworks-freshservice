import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { triggerKeyDown } from 'ember-keyboard';

module('Unit | Service | keyboard-shortcuts.client-details', function (hooks) {
  setupTest(hooks);

  let currentUser;
  let service;

  hooks.beforeEach(function () {
    currentUser = this.owner.lookup('service:current-user');
    currentUser.preferences = { shortcuts_enabled: true };

    const ClientDetailsShortcutsService = this.owner.factoryFor('service:keyboard-shortcuts.client-details');
    service = ClientDetailsShortcutsService.create();
  });
  
  test('keyboard should activate based on shortcuts enabled', async function (assert) {
    assert.ok(service.keyboardActivated, 'keyboardActivated is true when shortcuts is enabled');
});

  test('it should navigate to the previous page on ALT + LEFT ARROW', async function (assert) {
    let spy = sinon.spy();
    service.context = { navigatePrevPage: spy };

    await triggerKeyDown('Alt+ArrowLeft');

    assert.ok(spy.calledOnce, 'navigatePrevPage method is called when ALT + LEFT ARROW is triggered');
  });

  test('it should navigate to the next page on ALT + RIGHT ARROW', async function (assert) {
    let spy = sinon.spy();
    service.context = { navigateNextPage: spy };

    await triggerKeyDown('Alt+ArrowRight');

    assert.ok(spy.calledOnce, 'navigateNextPage method is called when ALT + RIGHT ARROW is triggered');
  });

  test('it should not trigger navigation if canBubbleUp returns false', async function (assert) {
    let spyPrev = sinon.spy();
    let spyNext = sinon.spy();

    service.context = {
      navigatePrevPage: spyPrev,
      navigateNextPage: spyNext,
    };

    // Stub canBubbleUp to return false
    sinon.stub(service, 'canBubbleUp').returns(false);

    await triggerKeyDown('Alt+ArrowLeft');
    await triggerKeyDown('Alt+ArrowRight');

    assert.notOk(spyPrev.called, 'navigatePrevPage is not called when canBubbleUp returns false');
    assert.notOk(spyNext.called, 'navigateNextPage is not called when canBubbleUp returns false');
  });
});
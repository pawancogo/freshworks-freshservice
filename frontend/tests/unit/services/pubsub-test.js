import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import WHITELISTED_EVENTS from 'freshservice/constants/whitelisted-events';

module('Unit | Service | pubsub', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(function () {
    this.service = this.owner.lookup('service:pubsub');
  });

  test('subscribe, unsubscribe test', function(assert) {
    assert.expect(2);
    const eventName = WHITELISTED_EVENTS.values().next().value;
    this.service.subscribe(eventName, () => assert.ok(true, 'Callback runs'));
    this.service.trigger(eventName);
    this.service.trigger(eventName);
    this.service.unsubscribe(eventName);
    this.service.trigger(eventName);
  });

  test('subscribeOnce test', function(assert) {
    assert.expect(1);
    const eventName = WHITELISTED_EVENTS.values().next().value;
    this.service.subscribeOnce(eventName, () => assert.ok(true, 'Callback runs once.')); // Despite triggering twice
    this.service.trigger(eventName);
    this.service.trigger(eventName);
    this.service.unsubscribe(eventName);
  });

  test('Testing an event that is not whitelisted', function(assert) {
    assert.expect(0);
    const eventName = 'reloadPage'; // An event that is not whitelisted.
    this.service.subscribeOnce(eventName, () => assert.ok(true, 'This assertion is not expected to be triggered'));
    this.service.trigger(eventName);
    this.service.unsubscribe(eventName);
  })
});

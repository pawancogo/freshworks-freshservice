import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Service | sockets/requested-item-rts', function(hooks) {
  setupTest(hooks);

  test('it exists and has default properties', function(assert) {
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    assert.ok(service);
    assert.strictEqual(service._socketActionsRts, null);
    assert.strictEqual(service.ticketDisplayId, null);
    assert.ok(service._requestedDocumentCallbacks instanceof Map);
  });

  test('channels() returns correct channel option and sets ticketDisplayId', function(assert) {
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    let ticketDisplayId = 'TKT-123';
    let channelOption = service.channels(ticketDisplayId);
    assert.strictEqual(service.ticketDisplayId, ticketDisplayId);
    assert.ok(channelOption.channelName.includes(ticketDisplayId));
    assert.strictEqual(typeof channelOption.options.messageHandler, 'function');
    assert.strictEqual(typeof channelOption.callback, 'function');
  });

  test('autoRefreshCallback logs subscription', function(assert) {
    assert.expect(2);
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    service.ticketDisplayId = 'TKT-456';
    let logCalled = false;
    let origLog = console.log;
    console.log = function(...args) {
      logCalled = true;
      assert.ok(args[0].includes('TKT-456'));
    };
    service.autoRefreshCallback();
    console.log = origLog;
    assert.ok(logCalled, 'console.log was called');
  });

  test('setContext and removeContext work as expected', function(assert) {
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    let ctx = { foo: 'bar' };
    service.setContext(ctx);
    assert.strictEqual(service._socketActionsRts, ctx);
    service.removeContext();
    assert.strictEqual(service._socketActionsRts, null);
  });

  test('subscribe and unsubscribe manage callbacks correctly', function(assert) {
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    let cb = () => {};
    service.subscribe(1, cb);
    assert.strictEqual(service._requestedDocumentCallbacks.get(1), cb);
    service.unsubscribe(1);
    assert.notOk(service._requestedDocumentCallbacks.has(1));
  });

  test('autoRefreshMessageHandler invokes correct callback with event data', function(assert) {
    assert.expect(1);
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    let eventData = { requested_item_id: 2, foo: 'bar' };
    service.subscribe(2, function(received) {
      assert.deepEqual(received, eventData);
    });
    let msg = JSON.stringify({ payload: { event_type: 'requested_document', data: eventData } });
    service.autoRefreshMessageHandler({ msg });
    service.unsubscribe(2);
  });

  test('autoRefreshMessageHandler handles missing callback gracefully', function(assert) {
    assert.expect(1);
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    let eventData = { requested_item_id: 'item3', foo: 'bar' };
    let msg = JSON.stringify({ payload: { event_type: 'requested_document', data: eventData } });
    service.autoRefreshMessageHandler({ msg });
    assert.ok(true, 'No error thrown for missing callback');
  });

  test('autoRefreshMessageHandler handles invalid JSON gracefully and logs error', function(assert) {
    assert.expect(2);
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    let errorLogged = false;
    let origError = console.error;
    console.error = function(msg) {
      errorLogged = true;
      assert.ok(String(msg).includes('Error in Request Item Auto Refresh Message Handler'));
    };
    service.autoRefreshMessageHandler({ msg: '{invalid json}' });
    console.error = origError;
    assert.ok(errorLogged, 'console.error was called');
  });

  test('subscribeChecklist and unsubscribeChecklist manage checklist callbacks', function(assert) {
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    let cb = () => {};
    service.subscribeChecklist(10, cb);
    assert.strictEqual(service._checklistCallbacks.get(10), cb);
    service.unsubscribeChecklist(10);
    assert.notOk(service._checklistCallbacks.has(10));
  });

  test('autoRefreshMessageHandler routes checklist_status to checklist callback', function(assert) {
    assert.expect(1);
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    let eventData = { requested_item_id: 5, checklist_status: 'checklist_matched', checklist_id: 'CLT-100' };
    service.subscribeChecklist(5, function(received) {
      assert.deepEqual(received, eventData);
    });
    let msg = JSON.stringify({ payload: { event_type: 'checklist_status', data: eventData } });
    service.autoRefreshMessageHandler({ msg });
    service.unsubscribeChecklist(5);
  });

  test('autoRefreshMessageHandler does not invoke document callback for checklist_status events', function(assert) {
    assert.expect(1);
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    let docCallbackCalled = false;
    service.subscribe(5, function() {
      docCallbackCalled = true;
    });
    service.subscribeChecklist(5, function() {});
    let msg = JSON.stringify({ payload: { event_type: 'checklist_status', data: { requested_item_id: 5 } } });
    service.autoRefreshMessageHandler({ msg });
    assert.notOk(docCallbackCalled, 'document callback not invoked for checklist_status');
    service.unsubscribe(5);
    service.unsubscribeChecklist(5);
  });

  test('autoRefreshMessageHandler ignores messages without requested_item_id', function(assert) {
    assert.expect(1);
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    let callbackCalled = false;
    service.subscribeChecklist(1, function() { callbackCalled = true; });
    let msg = JSON.stringify({ payload: { event_type: 'checklist_status', data: {} } });
    service.autoRefreshMessageHandler({ msg });
    assert.notOk(callbackCalled, 'callback not invoked when requested_item_id is missing');
    service.unsubscribeChecklist(1);
  });

  test('autoRefreshMessageHandler routes no_checklist_matched checklist_status to checklist callback', function(assert) {
    assert.expect(1);
    let service = this.owner.lookup('service:sockets/requested-item-rts');
    let eventData = { requested_item_id: 7, checklist_status: 'no_checklist_matched' };
    service.subscribeChecklist(7, function(received) {
      assert.deepEqual(received, eventData);
    });
    let msg = JSON.stringify({ payload: { event_type: 'checklist_status', data: eventData } });
    service.autoRefreshMessageHandler({ msg });
    service.unsubscribeChecklist(7);
  });
}); 
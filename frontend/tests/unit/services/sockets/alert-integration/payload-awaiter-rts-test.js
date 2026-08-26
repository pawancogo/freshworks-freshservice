import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import PayloadAwaiterRts from 'freshservice/services/sockets/alert-integration/payload-awaiter-rts'; //
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Unit | Service | sockets/alert-integration/payload-awaiter-rts', function(hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
		this.sinon = getSinonContext();

    this.service = PayloadAwaiterRts.create({
      socketActionsRts: {
        isInited: true,
        subscribeToChannel: this.sinon.stub(),
        unsubscribeChannel: this.sinon.stub(),
      },
    });
  });

  test('generateChannelOptions returns correct options', function(assert) {
    const messageHandler = () => {};
    const callback = () => {};
    const options = this.service.generateChannelOptions(messageHandler, callback);

    assert.deepEqual(options, [
      'fs_ams_integration_auto_payload',
      callback,
      {
        opt: 64,
        messageHandler,
      },
    ]);
  });

  test('subscribePayloadAwaiterChannel subscribes to channel when socket is initialized', function(assert) {
    const messageHandler = () => {};
    this.service.subscribePayloadAwaiterChannel(messageHandler);

    assert.ok(this.service.isSubscribed, 'isSubscribed is set to true');
    assert.ok(this.service.socketActionsRts.subscribeToChannel.calledOnce, 'subscribeToChannel is called once');
    assert.ok(this.service.socketActionsRts.subscribeToChannel.calledWith(
      'fs_ams_integration_auto_payload',
      this.sinon.match.func,
      {
        opt: 64,
        messageHandler,
      }
    ), 'subscribeToChannel is called with correct arguments');
  });

  test('subscribePayloadAwaiterChannel does not subscribe when socket is not initialized', function(assert) {
    this.service.socketActionsRts.isInited = false;
    const messageHandler = () => {};
    this.service.subscribePayloadAwaiterChannel(messageHandler);

    assert.notOk(this.service.isSubscribed, 'isSubscribed remains false');
    assert.notOk(this.service.socketActionsRts.subscribeToChannel.called, 'subscribeToChannel is not called');
  });

  test('unSubscribePayloadAwaiterChannel unsubscribes from channel when socket is initialized', function(assert) {
    this.service.unSubscribePayloadAwaiterChannel();

    assert.notOk(this.service.isSubscribed, 'isSubscribed is set to false');
    assert.ok(this.service.socketActionsRts.unsubscribeChannel.calledOnce, 'unsubscribeChannel is called once');
    assert.ok(this.service.socketActionsRts.unsubscribeChannel.calledWith(
      'fs_ams_integration_auto_payload',
      this.sinon.match.func,
      {
        opt: 64,
        messageHandler: undefined,
      }
    ), 'unsubscribeChannel is called with correct arguments');
  });

  test('unSubscribePayloadAwaiterChannel does not unsubscribe when socket is not initialized', function(assert) {
    this.service.socketActionsRts.isInited = false;
    this.service.unSubscribePayloadAwaiterChannel();

    assert.notOk(this.service.isSubscribed, 'isSubscribed remains false');
    assert.notOk(this.service.socketActionsRts.unsubscribeChannel.called, 'unsubscribeChannel is not called');
  });

	test('getTracerIndex returns correct traceId', function(assert) {
    const traceId = '12345';
    this.service.socketActionsRts = {
      rtsInstance: {
        traceId,
      },
    };

    assert.equal(this.service.getTracerIndex(), traceId, 'getTracerIndex returns the correct traceId');
  });

  test('getTracerIndex returns undefined when socketActionsRts is not set', function(assert) {
    this.service.socketActionsRts = null;

    assert.equal(this.service.getTracerIndex(), undefined, 'getTracerIndex returns undefined when socketActionsRts is not set');
  });

  test('setContext sets the socketActionsRts instance', function(assert) {
    const socketActionRtsInstance = { someKey: 'someValue' };
    this.service.setContext(socketActionRtsInstance);

    assert.deepEqual(this.service.socketActionsRts, socketActionRtsInstance, 'setContext sets the socketActionsRts instance correctly');
  });

  test('removeContext removes the socketActionsRts instance', function(assert) {
    this.service.socketActionsRts = { someKey: 'someValue' };
    this.service.removeContext();

    assert.equal(this.service.socketActionsRts, undefined, 'removeContext removes the socketActionsRts instance');
  });

  test('channels returns the correct channel configuration', function(assert) {
    const expectedChannels = [
      {
        channelName: 'fs_ams_integration_auto_payload',
        skipSubscription: true,
      },
    ];

    assert.deepEqual(this.service.channels(), expectedChannels, 'channels returns the correct channel configuration');
  });
});

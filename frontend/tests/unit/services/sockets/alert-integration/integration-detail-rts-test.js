import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import SocketsAlertIntegrationDetailsRtsService from 'freshservice/services/sockets/alert-integration/integration-details-rts'; // Adjust the import path as necessary
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';
import sinon from 'sinon';

module('Unit | Service | sockets/alert-integration/integration-details-rts', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(function() {
    this.service = SocketsAlertIntegrationDetailsRtsService.create({
      _payloadAwaiterRts: {
        channels: sinon.stub().returns(['channel1', 'channel2']),
        setContext: sinon.stub(),
        removeContext: sinon.stub(),
      },
      currentAccount: {},
    });
  });

  test('areChannelsSubscribed returns correct value', function(assert) {
    this.service._socketActionsRts = { areChannelsSubscribed: true };
    assert.ok(this.service.areChannelsSubscribed, 'areChannelsSubscribed returns true');

    this.service._socketActionsRts = { areChannelsSubscribed: false };
    assert.notOk(this.service.areChannelsSubscribed, 'areChannelsSubscribed returns false');
  });

  test('isIniting returns correct value', function(assert) {
    this.service._socketActionsRts = { isIniting: true };
    assert.ok(this.service.isIniting, 'isIniting returns true');

    this.service._socketActionsRts = { isIniting: false };
    assert.notOk(this.service.isIniting, 'isIniting returns false');
  });

  test('isInited returns correct value', function(assert) {
    this.service._socketActionsRts = { isInited: true };
    assert.ok(this.service.isInited, 'isInited returns true');

    this.service._socketActionsRts = { isInited: false };
    assert.notOk(this.service.isInited, 'isInited returns false');
  });

  test('socketActionsRts returns correct value', function(assert) {
    this.service._socketActionsRts = { someKey: 'someValue' };
    assert.deepEqual(this.service.socketActionsRts, { someKey: 'someValue' }, 'socketActionsRts returns correct value');
  });

  test('_payloadAwaiterChannels returns correct channels', function(assert) {
    assert.deepEqual(this.service._payloadAwaiterChannels(), ['channel1', 'channel2'], '_payloadAwaiterChannels returns correct channels');
  });

  test('_setupReferences sets up references correctly', function(assert) {
    this.service._setupReferences();
    assert.ok(this.service._socketActionsRts instanceof SocketActionsRts, '_setupReferences sets _socketActionsRts correctly');
    assert.ok(this.service._payloadAwaiterRts.setContext.calledOnce, '_setupReferences calls setContext on _payloadAwaiterRts');
  });

  test('_removeReferences removes references correctly', function(assert) {
    this.service._socketActionsRts = { someKey: 'someValue' };
    this.service._removeReferences();
    assert.equal(this.service._socketActionsRts, undefined, '_removeReferences removes _socketActionsRts');
    assert.ok(this.service._payloadAwaiterRts.removeContext.calledOnce, '_removeReferences calls removeContext on _payloadAwaiterRts');
  });

  test('prepareChannelOptions returns correct options', function(assert) {
    const options = this.service.prepareChannelOptions();
    assert.deepEqual(options, { channelOptions: ['channel1', 'channel2'] }, 'prepareChannelOptions returns correct options');
  });

  test('initializeRTSConnection initializes connection correctly', function(assert) {
    sinon.stub(this.service, '_setupReferences');
    sinon.stub(this.service, 'prepareChannelOptions').returns({ channelOptions: ['channel1', 'channel2'], extras: {} });
    this.service._socketActionsRts = { fetchRTSAccountInfo: sinon.stub(), isIniting: false };

    this.service.initializeRTSConnection();
    assert.ok(this.service._setupReferences.calledOnce, 'initializeRTSConnection calls _setupReferences');
    assert.ok(this.service._socketActionsRts.fetchRTSAccountInfo.calledOnce, 'initializeRTSConnection calls fetchRTSAccountInfo');
  });

  test('initializeRTSConnection does not reinitialize if reuseInstanceIfExisting is true and isIniting', function(assert) {
    this.service._socketActionsRts = { isIniting: true };
    sinon.stub(this.service, '_setupReferences');

    this.service.initializeRTSConnection({ reuseInstanceIfExisting: true });
    assert.notOk(this.service._setupReferences.called, 'initializeRTSConnection does not call _setupReferences');
  });

  test('_resetAndUnsubscribeChannels resets and unsubscribes channels correctly', function(assert) {
    this.service._socketActionsRts = { unsubscribeChannels: sinon.stub() };
    sinon.stub(this.service, '_removeReferences');

    this.service._resetAndUnsubscribeChannels(true);
    assert.ok(this.service._socketActionsRts.unsubscribeChannels.calledOnce, '_resetAndUnsubscribeChannels calls unsubscribeChannels');
    assert.ok(this.service._removeReferences.calledOnce, '_resetAndUnsubscribeChannels calls _removeReferences');
  });

  test('subscribeChannels subscribes to channels correctly', function(assert) {
    this.service._socketActionsRts = { subscribeToChannels: sinon.stub() };

    this.service.subscribeChannels(['channel1', 'channel2']);
    assert.ok(this.service._socketActionsRts.subscribeToChannels.calledOnce, 'subscribeChannels calls subscribeToChannels');
  });

  test('closeRTSConnection closes connection correctly', function(assert) {
    sinon.stub(this.service, '_resetAndUnsubscribeChannels');

    this.service.closeRTSConnection(true);
    assert.ok(this.service._resetAndUnsubscribeChannels.calledOnce, 'closeRTSConnection calls _resetAndUnsubscribeChannels');
  });
});

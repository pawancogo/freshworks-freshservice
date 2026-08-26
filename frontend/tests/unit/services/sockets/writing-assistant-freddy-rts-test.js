import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

const STUB_USER = {
	userId: 1
};

const STUB_ACCOUNT = {
	id: 1
};

const CALLBACK_OPT_TYPE = 64;
const CHANNEL_KEY = 'fs_writing_assistant';

const getMockChannelOptions = (channelName, callback, messageHandler) => {
	return [
		channelName,
		callback,
		{
			opt: CALLBACK_OPT_TYPE,
			messageHandler: messageHandler,
		}
	];
}

module('Unit | Service | sockets/writing-assistant-freddy-rts', function(hooks) {
  setupTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		const writingAssistantService = this.owner.factoryFor('service:sockets.writing-assistant-freddy-rts');
		this.service = writingAssistantService.create();
		const sinon = getSinonContext();
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);
		const SOCKET_RTS_INSTANCE = {
			rtsInstance: {
				traceId: 12345
			},
			isInited: true,
			subscribeToChannel: sinon.spy(),
			unsubscribeChannel: sinon.spy()
		}
		setProperties(this, {
			socketRtsInstance: SOCKET_RTS_INSTANCE,
			sinon
		});
	});
  test('when writing assistance is initialized', function(assert) {
		this.service.setContext(this.socketRtsInstance);
		assert.deepEqual(this.service.socketActionsRts, this.socketRtsInstance);
		assert.equal(this.service.getTracerIndex(), this.socketRtsInstance.rtsInstance.traceId, 'Trace index of the writing assistant')
    assert.ok(this.service.getChannelName().includes(`fs_writing_assistant_${STUB_USER.userId}_${STUB_ACCOUNT.id}`), 'returns channel name successfully');

		const channelName = this.service.getChannelName();
		assert.deepEqual(this.service.channels(), [
			{
				channelName,
				skipSubscription: true
			}
		], 'returns channels of the writing assistant successfully');

		const callbackSpy = this.sinon.spy();
		const messageHandlerSpy = this.sinon.spy();

		assert.deepEqual(this.service.generateChannelOptions(callbackSpy, CHANNEL_KEY, messageHandlerSpy), getMockChannelOptions(channelName, callbackSpy, messageHandlerSpy), 'returns channel options of the writing assistant successfully');

		this.service.subscribeFreddyChannel(callbackSpy, messageHandlerSpy, CHANNEL_KEY);
		assert.ok(this.socketRtsInstance.subscribeToChannel.calledWithExactly(...getMockChannelOptions(channelName, callbackSpy, messageHandlerSpy)), 'writing assistant is subscribed to channel successfully');

		this.service.unSubscribeFreddyChannel(callbackSpy, CHANNEL_KEY);
		assert.ok(this.socketRtsInstance.unsubscribeChannel.calledWithExactly(...getMockChannelOptions(channelName, callbackSpy)), 'writing assistant is unsubscribed to channel successfully');

		this.service.removeContext();
		assert.equal(this.socketActionsRts, undefined, 'removes the socket context successfully')
  });

	test('when writing assistance is not initialized', function(assert) {
		this.socketRtsInstance.isInited = false;
		this.service.setContext(this.socketRtsInstance);
		const callbackSpy = this.sinon.spy();
		const messageHandlerSpy = this.sinon.spy();

		this.service.subscribeFreddyChannel(callbackSpy, messageHandlerSpy, CHANNEL_KEY);
		assert.ok(this.socketRtsInstance.subscribeToChannel.notCalled, 'writing assistant is not subscribed to channel');
		
		this.service.unSubscribeFreddyChannel(callbackSpy, CHANNEL_KEY);
		assert.ok(this.socketRtsInstance.unsubscribeChannel.notCalled, 'writing assistant is not unsubscribed to channel');
  });
});

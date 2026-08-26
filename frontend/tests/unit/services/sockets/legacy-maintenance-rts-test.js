import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

const STUB_USER = {
	userId: 1
};

const STUB_ACCOUNT = {
	id: 1,
	isWritingAssistantEnabled: true
};

module('Unit | Service | sockets/legacy-maintenance-rts', function(hooks) {
  setupTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);
		const changeDetailsRts = this.owner.factoryFor('service:sockets.change-details-rts');
		const service = changeDetailsRts.create()
		const sinon = getSinonContext();
		const stubWritingAssistantFreddyRts = {
			setContext: sinon.spy(),
			removeContext: sinon.spy()
		};
		const setUpReferencesSpy = sinon.spy();
		const stubSetupReferences = () => {
			sinon.stub(service, '_socketActionsRts').value(stubSocketRts);
			setUpReferencesSpy();
		}
		const stubSocketRts = {
			isIniting: true,
			isInited: true,
			areChannelsSubscribed: true,
			fetchRTSAccountInfo: sinon.spy(),
			unsubscribeChannels: sinon.spy(),
			subscribeToChannels: sinon.spy()
		};
		setProperties(this, {
			service,
			sinon,
			stubWritingAssistantFreddyRts,
			setUpReferencesSpy,
			stubSetupReferences,
			stubSocketRts
		});
	});

	function stubSocketAndInitializeConnection() {
		//stub _setupReferences
		this.sinon.stub(this.service, '_setupReferences').value(this.stubSetupReferences);
		this.service.initializeRTSConnection();
	}

	test('should initialize rts connection', function(assert) {
		this.sinon.stub(this.service, '_writingAssistantFreddyRts').value(this.stubWritingAssistantFreddyRts);
		this.service.initializeRTSConnection();
		assert.ok(this.stubWritingAssistantFreddyRts.setContext.calledWithExactly(this.service._socketActionsRts), 'writing assistant context is set successfully');

		stubSocketAndInitializeConnection.call(this);
		assert.ok(this.setUpReferencesSpy.calledOnce, '_setupReferences function is called');
		assert.ok(this.stubSocketRts.fetchRTSAccountInfo.calledWithExactly([{ channelName: '*' }], { autoSubscribeAfterInit: false }), 'socket RTS fetchRTSAccountInfo is called');
	});

  test('when rts connection is established', function(assert) {
		const channelsSpy = this.sinon.spy();
		this.sinon.stub(this.service._writingAssistantFreddyRts, 'channels').value(channelsSpy);

		stubSocketAndInitializeConnection.call(this);

		assert.equal(this.service.isIniting, this.stubSocketRts.isIniting, 'rts service returns isIniting successfully');
		assert.equal(this.service.isInited, this.stubSocketRts.isInited, 'rts service returns isInited successfully');
		assert.equal(this.service.areChannelsSubscribed, this.stubSocketRts.areChannelsSubscribed, 'rts service returns areChannelsSubscribed successfully');

		this.service._writingAssistantChannels();
		assert.ok(channelsSpy.calledOnce, "rts service returns channels successfully");
  });

	test('should subscribe to channels', function(assert) {
		stubSocketAndInitializeConnection.call(this);

		const channels = ['testChannels'];
		this.service.subscribeChannels(channels);
		assert.ok(this.stubSocketRts.subscribeToChannels.calledWithExactly(channels), 'rts service is subscribed to channels successfully');
	});

	test('should close RTS connection', function(assert) {
		const removeContextSpy = this.sinon.spy();
		this.sinon.stub(this.service._writingAssistantFreddyRts, 'removeContext').value(removeContextSpy);
		stubSocketAndInitializeConnection.call(this);

		this.service.closeRTSConnection(true);
		assert.notOk(this.service._socketActionsRts, 'socketActionsRts references are removed successfully');
		assert.ok(this.stubSocketRts.unsubscribeChannels.calledOnce, 'rts service is unsubscribed to channels successfully');
		assert.ok(removeContextSpy.calledOnce, 'rts service removed the writing assistant context successfully');
	});

	test('should initialize RTS connection with options', function(assert) {
		const setUpReferencesSpy = this.sinon.spy();
		this.sinon.stub(this.service, '_setupReferences').value(setUpReferencesSpy);
		this.sinon.stub(this.service, '_socketActionsRts').value(this.stubSocketRts);

		// when reuseInstanceIfExisting is true
		this.service.initializeRTSConnection({ reuseInstanceIfExisting: true });
		assert.ok(setUpReferencesSpy.notCalled, 'connection is established without creating another rts instance');

		// when reuseInstanceIfExisting is false
		this.service.initializeRTSConnection({ reuseInstanceIfExisting: false });
		assert.ok(setUpReferencesSpy.called, 'connection is established by creating another rts instance');
  });

	test('when writing assistant is not enabled', function(assert) {
		stubCurrentAccount({
			id: 1,
			isWritingAssistantEnabled: false
		});
		const channelsSpy = this.sinon.spy();
		this.sinon.stub(this.service._writingAssistantFreddyRts, 'channels').value(channelsSpy);
		stubSocketAndInitializeConnection.call(this);

		const channels = this.service._writingAssistantChannels();

		assert.ok(channelsSpy.notCalled, 'writingAssistantFreddyRts channels method is not called');
		assert.deepEqual(channels, [], 'channels is empty as writing assistant is not enabled');
	});
});

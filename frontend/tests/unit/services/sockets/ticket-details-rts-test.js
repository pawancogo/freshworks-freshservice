import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';

const CHANNEL_NAME = 'fs_tkt_comm_update_1';
const STUB_ACCOUNT = {
	id: 1,
	isWritingAssistantEnabled: true,
	isFreddyCopilotEnabled: true,
	features: ['collision'],
};
module('Unit | Service | sockets/ticket-details-rts', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount(STUB_ACCOUNT);
		const ticketDetailsRts = this.owner.factoryFor(
			'service:sockets.ticket-details-rts'
		);
		const service = ticketDetailsRts.create();
		const sinon = getSinonContext();
		const setUpReferencesSpy = sinon.spy();
		const stubSetupReferences = () => {
			sinon.stub(service, '_socketActionsRts').value(stubSocketRts);
			sinon.stub(service, 'ticketDisplayId').value(1);
			setUpReferencesSpy();
		};
		const stubSocketRts = {
			isIniting: true,
			isInited: true,
			areChannelsSubscribed: true,
			fetchRTSAccountInfo: sinon.spy(),
			unsubscribeChannels: sinon.spy(),
			subscribeToChannels: sinon.spy(),
		};

		setProperties(this, {
			service,
			sinon,
			setUpReferencesSpy,
			stubSetupReferences,
			stubSocketRts,
		});
	});

	function stubSocketAndInitializeConnection() {
		this.sinon
			.stub(this.service, '_setupReferences')
			.value(this.stubSetupReferences);
		this.service.initializeRTSConnection(1);
	}
	test('ticket details rts is initialized', function (assert) {
		stubSocketAndInitializeConnection.call(this);
		assert.equal(
			this.service._communicationUpdatesChannels()[0].channelName,
			CHANNEL_NAME,
			'Ticket details RTS is successfully initialized'
		);
		assert.ok(
			this.service.socketActionsRts,
			'Ticket details RTS socketActionsRts is created successfully'
		);
		assert.equal(
			this.service.isIniting,
			this.stubSocketRts.isIniting,
			'Ticket details RTS service returns isIniting successfully'
		);
		assert.equal(
			this.service.isInited,
			this.stubSocketRts.isInited,
			'Ticket details RTS service returns isInited successfully'
		);
		assert.equal(
			this.service.areChannelsSubscribed,
			this.stubSocketRts.areChannelsSubscribed,
			'Ticket details RTS service returns areChannelsSubscribed successfully'
		);
	});

	test('should subscribe to channels and close RTS connection', function (assert) {
		stubSocketAndInitializeConnection.call(this);
		const channels = ['testChannels'];
		this.service.subscribeChannels(channels);
		assert.ok(
			this.stubSocketRts.subscribeToChannels.calledWithExactly(channels),
			'Ticket details RTS service is subscribed to channels successfully'
		);
		this.service.closeRTSConnection();
		assert.notOk(
			this.service._socketActionsRts,
			'socketActionsRts references are removed successfully'
		);
	});
});

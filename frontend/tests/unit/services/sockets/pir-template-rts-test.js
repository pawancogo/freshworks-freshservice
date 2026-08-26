import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from 'sinon';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

const STUB_USER = {
	userId: 1,
};

const STUB_ACCOUNT = {
	id: 1,
};

const CHANNEL_KEY = 'fs_pir_template';

const mockPIRTemplateMessage = {
	channel: 'fs_pir_template',
	event: 'send',
	msg: '{\\"<html><head><meta http-equiv=\\"Content-Type\\<div>Test Template</div><meta/><head/><html/>\\"}',
};

const mockPIRTemplateResponse = {
	msg: JSON.stringify(mockPIRTemplateMessage),
};

module('Unit | Service | sockets/pir-template-rts', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		const pirTemplateRTSService = this.owner.factoryFor(
			'service:sockets.pir-template-rts'
		);
		this.service = pirTemplateRTSService.create();
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);
	});

	test('when pir template rts is initialized', function (assert) {
		this.service.initializeRTSConnection();

		assert.equal(
			this.service.getChannelName(),
			`${CHANNEL_KEY}_${STUB_ACCOUNT.id}_${STUB_USER.userId}_${this.service.uniqueId}`,
			'PIR Template RTS is successfully initialized'
		);
	});

	test('when pir template rts is skipped if already connection is present', function (assert) {
		this.service.initializeRTSConnection();
		const initiatedConnection = this.service._socketActionsRts;

		this.service._socketActionsRts.isIniting = true;

		this.service.initializeRTSConnection();

		assert.equal(
			this.service._socketActionsRts,
			initiatedConnection,
			'PIR template RTS is successfully reused without initialising'
		);
	});

	test('when pir template rts is initialized and subscribed separately', function (assert) {
		this.service.initializeRTSConnection();

		this.service._socketActionsRts.rtsInstance = {
			traceId: 1,
		};

		const traceId = this.service.getTracerIndex();

		assert.equal(
			traceId,
			this.service._socketActionsRts.rtsInstance.traceId,
			'Trace id is assigned successfully'
		);
		assert.equal(
			this.service.getChannelName(),
			`${CHANNEL_KEY}_${STUB_ACCOUNT.id}_${STUB_USER.userId}_${this.service.uniqueId}`,
			'PIR Template RTS is successfully initialized'
		);

		this.service._socketActionsRts.subscribeToChannels = sinon.stub();

		this.service.subscribeChannel(() => {});

		assert.ok(
			this.service._socketActionsRts.subscribeToChannels.calledOnce,
			'Subscribe channels called separately from initialization'
		);
	});

	test('when pir template rts is closed', function (assert) {
		const socketCallback = sinon.stub();
		this.service.initializeRTSConnection();

		this.service._socketActionsRts._onSocketConnection();

		this.service._socketActionsRts._closeRTSSocket(socketCallback);
		assert.ok(
			socketCallback.calledOnce,
			'Socket Actions RTS connection closed successfully'
		);

		this.service.closeRTSConnection();
		assert.equal(
			this.service.callback,
			null,
			'PIR Template RTS is successfully closed'
		);
	});

	test('when message is sent via rts channel', function (assert) {
		const callback = sinon.stub();

		this.service.initializeRTSConnection();
		this.service.subscribeChannel(callback);
		this.service.autoRefreshMessageHandler(mockPIRTemplateResponse);

		assert.ok(
			callback.calledOnceWithExactly(mockPIRTemplateMessage),
			'PIR Template RTS callback is called with the message'
		);
	});
});

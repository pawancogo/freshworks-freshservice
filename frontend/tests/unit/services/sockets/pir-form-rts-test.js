import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from "freshservice/tests/lib/intl";
import sinon from 'sinon';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

const STUB_USER = {
	userId: 1
};

const STUB_ACCOUNT = {
	id: 1
};

const CHANNEL_KEY = 'fs_ticket_update';

const mockPIRAdd = {
	msg: '{"payload":"{\\"notification_type\\":\\"ticket_update\\",\\"extra\\":\\"{\\\\\\"model_changes\\\\\\":\\\\\\"{\\\\\\\\\\\\\\"post_incident_report\\\\\\\\\\\\\\":{\\\\\\\\\\\\\\"added\\\\\\\\\\\\\\":{\\\\\\\\\\\\\\"id\\\\\\\\\\\\\\":1}}}\\\\\\"}\\"}"}'
};

const mockError = {
	msg: '{"errors":{"code":"INVALID_DATA","message":"Atleast conversion is required"}}'
};

module('Unit | Service | sockets/pir-form-rts', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		const pirFormRTSService = this.owner.factoryFor('service:sockets.pir-form-rts');
		this.service = pirFormRTSService.create();
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(STUB_USER);
	});

	test('when pir rts is initialized', function (assert) {
		this.service.initializeRTSConnection(1, {
			callback: () => { }
		});

		assert.equal(this.service.getChannelName(), `${CHANNEL_KEY}_1`, 'PIR Form RTS is successfully initialized');
	});

	test('when pir rts is skipped if already connection is present', function (assert) {
		const callback1 = () => { };
		const callback2 = () => { };
		this.service.initializeRTSConnection(1, {
			callback: callback1
		});

		const isPIRConnected = this.service.isConnected;

		assert.notOk(isPIRConnected, 'PIR RTS is not connected when its initialized');

		this.service._socketActionsRts.isIniting = true;

		this.service.initializeRTSConnection(1, {
			callback: callback2,
			reuseInstanceIfExisting: true
		})

		assert.deepEqual(this.service.callback, callback1, 'PIR Form RTS is successfully reused without initialising');
	});

	test('when pir rts is initialized and subscribed seperately', function (assert) {
		this.service.initializeRTSConnection(1, {
			callback: () => { },
			autoSubscribeAfterInit: false
		});

		this.service._socketActionsRts.rtsInstance = {
			traceId: 1
		}

		const traceId = this.service.getTracerIndex();

		assert.equal(traceId, this.service._socketActionsRts.rtsInstance.traceId, 'Trace id is assigned successfully');
		assert.equal(this.service.getChannelName(), `${CHANNEL_KEY}_1`, 'PIR Form RTS is successfully initialized');

		this.service._socketActionsRts.subscribeToChannels = sinon.stub();

		this.service.subscribeChannels();

		assert.ok(this.service._socketActionsRts.subscribeToChannels.calledOnce, 'Subscribe channels called seperately from initialization');
	});

	test('when pir rts is closed', function (assert) {
		const callback = () => { };
		const socketCallback = sinon.stub();
		this.service.initializeRTSConnection(1, {
			callback
		});

		assert.deepEqual(this.service.callback, callback, 'PIR Form RTS is successfully initialised');

		this.service._socketActionsRts._onSocketConnection();

		this.service._socketActionsRts._closeRTSSocket(socketCallback);
		assert.ok(socketCallback.calledOnce, 'Socket Actions RTS connection closed successfully');

		this.service.closeRTSConnection();
		assert.equal(this.service.callback, null, 'PIR Form RTS is successfully closed');
	});

	test('when message is sent via rts channel after pir is added', function (assert) {
		const callback = sinon.stub();
		this.service.initializeRTSConnection(1, {
			callback
		});

		this.service.autoRefreshMessageHandler(mockPIRAdd);

		assert.ok(callback.calledOnceWithExactly({ id: 1 }), 'PIR Form RTS callback is called with added pir id');
	});

	test('when error is sent via rts channel', function (assert) {
		const callback = sinon.stub();
		let failureToastrSpy = spyFlashMessage("danger");
		let EXPECTED_TOASTR_MSG = this.intl.t("fs.tickets.post_incident_report.freddy.errors.invalid_data");

		this.service.initializeRTSConnection(1, {
			callback
		});

		this.service.autoRefreshMessageHandler(mockError);

		assert.ok(failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG, { sticky: true }), 'Error is thrown with INVALID_DATA key');
	});
});

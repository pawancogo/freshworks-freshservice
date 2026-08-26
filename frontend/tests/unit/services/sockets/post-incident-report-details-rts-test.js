import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';

module(
	'Unit | Service | sockets/post-incident-report-details-rts',
	function (hooks) {
		setupTest(hooks);

		let service;
		let mockPostIncidentReportRts;

		hooks.beforeEach(function () {
			service = this.owner.lookup(
				'service:sockets.post-incident-report-details-rts'
			);
			mockPostIncidentReportRts = this.owner.lookup(
				'service:sockets.post-incident-report-rts'
			);

			service._postIncidentReportRts = mockPostIncidentReportRts;

			sinon.stub(mockPostIncidentReportRts, 'channels').returns({
				channelName: 'fs_tkt_pir_update_123',
				options: { opt: 64, messageHandler: () => {} },
			});
			sinon.stub(mockPostIncidentReportRts, 'setContext').returns();
			sinon.stub(mockPostIncidentReportRts, 'removeContext').returns();
			sinon.stub(mockPostIncidentReportRts, 'resetUpdates').returns();
		});

		hooks.afterEach(function () {
			sinon.restore();
		});

		test('should return correct initialization states', function (assert) {
			assert.false(
				service.isRTSInitializing,
				'isRTSInitializing returns false when no socket connection'
			);
			assert.false(
				service.isRTSInitialized,
				'isRTSInitialized returns false when no socket connection'
			);

			service._socketActionsRts = {
				isIniting: true,
				isInited: false,
			};

			assert.true(
				service.isRTSInitializing,
				'isRTSInitializing returns true when socket is initializing'
			);
			assert.false(
				service.isRTSInitialized,
				'isRTSInitialized returns false when socket is not initialized'
			);

			service._socketActionsRts.isIniting = false;
			service._socketActionsRts.isInited = true;

			assert.false(
				service.isRTSInitializing,
				'isRTSInitializing returns false when socket is not initializing'
			);
			assert.true(
				service.isRTSInitialized,
				'isRTSInitialized returns true when socket is initialized'
			);
		});

		test('should prepare channel options with valid parameters', function (assert) {
			const ticketDisplayId = '123';
			const moduleName = 'ticket';

			const result = service.prepareChannelOptions(ticketDisplayId, moduleName);

			assert.ok(result.channelOptions, 'channelOptions is present');
			assert.equal(
				result.channelOptions.length,
				1,
				'channelOptions has one channel'
			);
			assert.equal(
				result.channelOptions[0].channelName,
				'fs_tkt_pir_update_123',
				'Channel name is correct'
			);
			assert.notOk(result.extras, 'extras is not set for valid parameters');
		});

		test('should prepare channel options with wildcard for invalid parameters', function (assert) {
			const result = service.prepareChannelOptions(null, null);

			assert.ok(result.channelOptions, 'channelOptions is present');
			assert.equal(
				result.channelOptions.length,
				1,
				'channelOptions has one channel'
			);
			assert.equal(
				result.channelOptions[0].channelName,
				'*',
				'Channel name is wildcard'
			);
			assert.ok(result.extras, 'extras is present');
			assert.false(
				result.extras.autoSubscribeAfterInit,
				'autoSubscribeAfterInit is false'
			);
		});

		test('should skip connection when already initializing', function (assert) {
			service._socketActionsRts = {
				isIniting: true,
				isInited: false,
			};

			const result = service._shouldSkipConnection('123', 'ticket');

			assert.true(result, 'Should skip connection when initializing');
		});

		test('should skip connection when already connected to same ticket', function (assert) {
			service._socketActionsRts = {
				isIniting: false,
				isInited: true,
			};
			service._currentTicketDisplayId = '123';
			service._currentModuleName = 'ticket';

			const result = service._shouldSkipConnection('123', 'ticket');

			assert.true(
				result,
				'Should skip connection when already connected to same ticket'
			);
		});

		test('should not skip connection for different ticket', function (assert) {
			service._socketActionsRts = {
				isIniting: false,
				isInited: true,
			};
			service._currentTicketDisplayId = '123';
			service._currentModuleName = 'ticket';

			const result = service._shouldSkipConnection('456', 'ticket');

			assert.false(result, 'Should not skip connection for different ticket');
		});

		test('should initialize RTS connection', function (assert) {
			const ticketDisplayId = '123';
			const moduleName = 'ticket';

			const mockSocketActionsRts = {
				fetchRTSAccountInfo: sinon.stub(),
				isIniting: false,
				isInited: false,
			};

			sinon.stub(service, '_setupReferences').callsFake(() => {
				service._socketActionsRts = mockSocketActionsRts;
				service._postIncidentReportRts.setContext(mockSocketActionsRts);
			});

			service.initializeRTSConnection(ticketDisplayId, moduleName);

			assert.equal(
				service._currentTicketDisplayId,
				ticketDisplayId,
				'Current ticket display ID is set'
			);
			assert.equal(
				service._currentModuleName,
				moduleName,
				'Current module name is set'
			);
			assert.true(
				service._setupReferences.calledOnce,
				'_setupReferences is called'
			);
			assert.true(
				mockSocketActionsRts.fetchRTSAccountInfo.calledOnce,
				'fetchRTSAccountInfo is called'
			);
			assert.true(
				mockPostIncidentReportRts.setContext.calledWith(mockSocketActionsRts),
				'PIR RTS context is set'
			);
		});

		test('should skip initialization when already connected', function (assert) {
			const ticketDisplayId = '123';
			const moduleName = 'ticket';

			service._socketActionsRts = {
				isIniting: false,
				isInited: true,
			};
			service._currentTicketDisplayId = ticketDisplayId;
			service._currentModuleName = moduleName;

			const setupStub = sinon.stub(service, '_setupReferences');

			service.initializeRTSConnection(ticketDisplayId, moduleName);

			assert.false(
				setupStub.called,
				'_setupReferences is not called when skipping'
			);
		});

		test('should close RTS connection', function (assert) {
			const mockSocketActionsRts = {
				unsubscribeChannels: sinon.stub(),
			};
			service._socketActionsRts = mockSocketActionsRts;
			service._currentTicketDisplayId = '123';
			service._currentModuleName = 'ticket';

			service.closeRTSConnection();

			assert.ok(
				mockSocketActionsRts.unsubscribeChannels.calledWith(true),
				'Channels are unsubscribed with close socket flag'
			);
			assert.notOk(service._socketActionsRts, 'Socket reference is removed');
			assert.equal(
				service._currentTicketDisplayId,
				null,
				'Current ticket display ID is reset'
			);
			assert.equal(
				service._currentModuleName,
				null,
				'Current module name is reset'
			);
			assert.ok(
				mockPostIncidentReportRts.removeContext.called,
				'PIR RTS context is removed'
			);
		});

		test('should handle cleanup when socket is null', function (assert) {
			service._socketActionsRts = null;
			service.closeRTSConnection();
			assert.ok(
				mockPostIncidentReportRts.removeContext.called,
				'PIR RTS context is still removed'
			);
		});
	}
);

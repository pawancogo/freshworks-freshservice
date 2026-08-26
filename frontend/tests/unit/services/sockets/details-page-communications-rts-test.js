import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module(
	'Unit | Service | sockets/details-page-communications-rts',
	function (hooks) {
		setupTest(hooks);

		let service;

		hooks.beforeEach(function () {
			service = this.owner.lookup(
				'service:sockets.details-page-communications-rts'
			);
		});

		test('should set and remove socketActionsRts context', function (assert) {
			const mockSocketActionsRts = { mockKey: 'mockValue' };

			// Set context
			service.setContext(mockSocketActionsRts);
			assert.strictEqual(
				service.socketActionsRts,
				mockSocketActionsRts,
				'SocketActionsRts context is set correctly'
			);

			// Remove context
			service.removeContext();
			assert.strictEqual(
				service.socketActionsRts,
				undefined,
				'SocketActionsRts context is removed correctly'
			);
		});

		test('should prepare channel options correctly', function (assert) {
			const ticketDisplayId = 123;
			const moduleName = 'ticket';

			const channelOptions = service.channels(ticketDisplayId, moduleName);

			assert.strictEqual(
				channelOptions.channelName,
				`fs_tkt_comm_update_${ticketDisplayId}`,
				'Channel name is prepared correctly'
			);
			assert.strictEqual(
				channelOptions.options.opt,
				64,
				'Callback option type is set correctly'
			);
			assert.strictEqual(
				typeof channelOptions.options.messageHandler,
				'function',
				'Message handler is set correctly'
			);
		});

		test('should handle incoming messages and update communication details', function (assert) {
			const mockData = {
				msg: JSON.stringify({
					channel_type: 'zoom',
				}),
			};

			service.messageHandler(mockData);

			assert.strictEqual(
				service.updates.zoom.updatesCount,
				1,
				'Updates count is incremented correctly'
			);
			assert.true(
				service.updates.zoom.visible,
				'Updates visibility is set correctly'
			);
		});

		test('should reset updates for a specific channel', function (assert) {
			service.updates = {
				zoom: { updatesCount: 5, visible: true },
			};

			service.resetChannelUpdates('zoom');

			assert.strictEqual(
				service.updates.zoom.updatesCount,
				0,
				'Updates count is reset correctly'
			);
			assert.false(
				service.updates.zoom.visible,
				'Updates visibility is reset correctly'
			);
		});

		test('should reset all updates', function (assert) {
			service.updates = {
				zoom: { updatesCount: 5, visible: true },
			};

			service.resetAllUpdates();

			assert.strictEqual(
				service.updates.zoom.updatesCount,
				0,
				'All updates count is reset correctly'
			);
			assert.false(
				service.updates.zoom.visible,
				'All updates visibility is reset correctly'
			);
		});
	}
);

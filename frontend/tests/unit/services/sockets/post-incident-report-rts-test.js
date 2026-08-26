import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Service | sockets/post-incident-report-rts', function (hooks) {
	setupTest(hooks);

	let service;

	hooks.beforeEach(function () {
		service = this.owner.lookup('service:sockets.post-incident-report-rts');
	});

	test('should set and remove socketActionsRts context', function (assert) {
		const mockSocketActionsRts = { mockKey: 'mockValue' };

		service.setContext(mockSocketActionsRts);
		assert.strictEqual(
			service.socketActionsRts,
			mockSocketActionsRts,
			'SocketActionsRts context is set correctly'
		);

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
			`fs_tkt_pir_update_${ticketDisplayId}`,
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

	test('should return null for invalid channel parameters', function (assert) {
		let channelOptions = service.channels(null, 'ticket');
		assert.strictEqual(
			channelOptions,
			null,
			'Returns null when ticketDisplayId is missing'
		);

		channelOptions = service.channels(123, null);
		assert.strictEqual(
			channelOptions,
			null,
			'Returns null when moduleName is missing'
		);
	});

	test('should handle incoming messages and update state', function (assert) {
		const mockCurrentUser = this.owner.lookup('service:current-user');
		mockCurrentUser.userId = 456;

		const mockData = {
			msg: JSON.stringify({
				metadata: {
					actor_id: 123,
				},
			}),
		};

		service.messageHandler(mockData);

		assert.strictEqual(
			service.updates.updatesCount,
			1,
			'Updates count is incremented correctly'
		);
		assert.true(service.updates.visible, 'Updates visibility is set correctly');
	});

	test('should ignore self-initiated actions', function (assert) {
		const mockCurrentUser = this.owner.lookup('service:current-user');
		mockCurrentUser.userId = 123;

		const mockData = {
			msg: JSON.stringify({
				metadata: {
					actor_id: 123,
				},
			}),
		};

		const initialUpdatesCount = service.updates.updatesCount;
		service.messageHandler(mockData);

		assert.strictEqual(
			service.updates.updatesCount,
			initialUpdatesCount,
			'Updates count is not incremented for self-initiated actions'
		);
	});

	test('should reset updates correctly', function (assert) {
		service.updates = { updatesCount: 5, visible: true };

		service.resetUpdates();

		assert.strictEqual(
			service.updates.updatesCount,
			0,
			'Updates count is reset correctly'
		);
		assert.false(
			service.updates.visible,
			'Updates visibility is reset correctly'
		);
	});
});

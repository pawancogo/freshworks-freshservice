import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module(
	'Unit | Service | sockets/ticket-details-auto-refresh-rts',
	function (hooks) {
		setupTest(hooks);

		hooks.beforeEach(function () {
			const ticketDetailsAutoRefreshRts = this.owner.factoryFor(
				'service:sockets.ticket-details-auto-refresh-rts'
			);
			this.service = ticketDetailsAutoRefreshRts.create();
			this.service.createdConversations = 10;
			this.service.ticketUpdates = 10;
			this.service.zoomUpdateDetails = { updatesCount: 10, visible: true };
		});

		test('Resetting notification values', function (assert) {
			this.service.resetUpdates();
			assert.equal(
				this.service.createdConversations,
				0,
				'Created conversations reseted to 0'
			);
			assert.equal(this.service.ticketUpdates, 0, 'Ticket updates reseted to 0');
		});
	}
);

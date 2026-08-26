import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';

module('Unit | Service | requested-items', function (hooks) {
	setupTest(hooks);

	test('loadRequestedItems resolves empty when ticketId is null', async function (assert) {
		const service = this.owner.lookup('service:requested-items');
		const result = await service.loadRequestedItems(null);
		assert.deepEqual(result.records, []);
		assert.deepEqual(result.meta, {});
	});

	test('loadRequestedItems resolves empty when ticketId is undefined', async function (assert) {
		const service = this.owner.lookup('service:requested-items');
		const result = await service.loadRequestedItems(undefined);
		assert.deepEqual(result.records, []);
		assert.deepEqual(result.meta, {});
	});

	test('loadRequestedItems returns same in-flight promise for concurrent calls', async function (assert) {
		const store = this.owner.lookup('service:store');
		let resolveQuery;
		const deferred = new Promise((resolve) => {
			resolveQuery = resolve;
		});
		const queryStub = sinon.stub(store, 'query').returns(deferred);

		const service = this.owner.lookup('service:requested-items');
		const first = service.loadRequestedItems(404);
		const second = service.loadRequestedItems(404);
		assert.strictEqual(first, second, 'dedupes concurrent loads for the same ticket');

		const mockCollection = { toArray: () => [], meta: {} };
		resolveQuery(mockCollection);
		await first;
		queryStub.restore();
	});

	test('invalidateTicket does not call meta delete when ticketId is null or undefined', function (assert) {
		const service = this.owner.lookup('service:requested-items');
		const delSpy = sinon.spy(service._metaByTicketId, 'delete');
		service.invalidateTicket(null);
		service.invalidateTicket(undefined);
		assert.ok(delSpy.notCalled);
		delSpy.restore();
	});

	test('invalidateTicket deletes cached meta for a ticket', async function (assert) {
		const store = this.owner.lookup('service:store');
		const queryStub = sinon.stub(store, 'query').resolves({
			toArray: () => [],
			meta: { page: 1 },
		});
		const service = this.owner.lookup('service:requested-items');

		await service.loadRequestedItems(55, false);
		assert.ok(service._metaByTicketId.has('55'), 'meta is stored after network load');

		service.invalidateTicket(55);
		assert.notOk(service._metaByTicketId.has('55'), 'invalidateTicket removes meta entry');

		queryStub.restore();
	});
});

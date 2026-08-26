import { module, test } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import resetStorages from 'ember-local-storage/test-support/reset-storage';

module('Acceptance | Controller | module-sam | Index', function (hooks) {
	setupApplicationTest(hooks);
	setupSinonSandbox(hooks);

	let sinon, controller;

	hooks.beforeEach(async function () {
		sinon = getSinonContext();
		const mockLocalStore = {
			data: { 'qp:1:1': { isSideBarEnabled: false } },
			get(key) {
				return this.data[key] || null;
			},
			set(key, value) {
				this.data[key] = value;
			},
		};
		stubCurrentUser();
		stubCurrentAccount();
		controller = this.owner.lookup('controller:sam/index');
		controller.set('localStore', mockLocalStore);
	});

	hooks.afterEach(function () {
		resetStorages();
	});

	test('should send pageTransition action', async function (assert) {
		const sendEventStub = sinon.stub(controller, 'send');
		const params = { page: 2 };
		await controller.pageTransition(params);
		assert.ok(sendEventStub.calledOnceWithExactly('prevNextpage', params));
	});

	test('should send sortTransition action', async function (assert) {
		const sendEventStub = sinon.stub(controller, 'send');
		const params = { sortBy: 'name' };
		await controller.sortTransition(params);
		assert.ok(sendEventStub.calledOnceWithExactly('sortingPage', params));
	});

	test('should toggle sidebar correctly', async function (assert) {
		assert.notOk(controller.isSideBarEnabled);
		await controller.toggleSidebar();
		assert.ok(controller.isSideBarEnabled);
		await controller.toggleSidebar(false);
		assert.notOk(controller.isSideBarEnabled);

		const localStoreData = controller.localStore.get('qp:1:1');
		assert.notOk(localStoreData.isSideBarEnabled);
	});

	test('should apply filters and transition correctly', async function (assert) {
		const transitionStub = sinon.stub(controller, 'transitionToRoute');
		const sendEventStub = sinon.stub(controller, 'send');
		const queryParams = { filter: 'active' };
		await controller.applyFilter(queryParams);
		assert.ok(transitionStub.calledOnceWithExactly('sam', { queryParams }));
		assert.ok(sendEventStub.calledOnceWithExactly('resetPageScroll'));
	});

	test('should reset filter and transition correctly', async function (assert) {
		const transitionStub = sinon.stub(controller, 'transitionToRoute');
		const queryParams = { filter: null };
		await controller.resetFilter(queryParams);
		assert.strictEqual(controller.filter, null);
		assert.ok(transitionStub.calledOnceWithExactly('sam', { queryParams }));
	});
});

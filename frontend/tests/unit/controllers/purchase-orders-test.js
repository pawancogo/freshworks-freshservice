import { module, test } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import resetStorages from 'ember-local-storage/test-support/reset-storage';

module('Acceptance | Controller | Purchase Order | Index', function (hooks) {
	setupApplicationTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	let sinon, controller;

	hooks.beforeEach(async function () {
		sinon = getSinonContext();
		const mockLocalStore = {
			data: { 'qp:1:1' : { isSideBarEnabled : false } },
			get(key) {
				return this.data[key] || null;
			},
			set(key, value) {
				this.data[key] = value;
			},
		}
		stubCurrentUser();
        stubCurrentAccount()
		controller = this.owner.lookup('controller:purchase-orders/index');
		controller.set('localStore', mockLocalStore);
	});
	
	hooks.afterEach(function () {
		resetStorages();
	});
	
	test('should update local store on sidebar toggle', async function (assert) {
		controller.setPage(2);

		// Initial state
		assert.notOk(
			controller.isSideBarEnabled,
			'Sidebar is disabled by default'
		);

		// Enable sidebar
		await controller.toggleSidebar();
		assert.ok(controller.isSideBarEnabled, 'Sidebar is enabled after toggle');
		assert.ok(controller.localStore.get('qp:1:1').isSideBarEnabled, 'Local store is updated with enabled sidebar state');

		// Disable sidebar
		await controller.toggleSidebar();
		assert.notOk(controller.isSideBarEnabled, 'sidebar is disabled after toggle');
		assert.notOk(controller.localStore.get('qp:1:1').isSideBarEnabled, 'Local store is updated with disabled sidebar state');

		await controller.toggleSidebar(false);
		assert.notOk(controller.isSideBarEnabled, 'sidebar should not toggle if false is passed');
		assert.notOk(controller.localStore.get('qp:1:1').isSideBarEnabled, 'local store is still in disabled state');
	});

	test('should navigate correctly with query params', async function (assert) {
		const transitionStub = sinon.stub(controller, 'transitionToRoute');
		const sendEventStub = sinon.stub(controller, 'send');

		// Apply route transition
		await controller.routeToSelfWithParams({ filter: 'active' });
		await controller.applyFilter({ filter: '{}' });
		assert.ok(sendEventStub.calledOnceWithExactly('resetPageScroll'), 'reset scroll event is triggered');
		await controller.resetFilter({ filter: null });
		await controller.refresh();
		assert.ok(sendEventStub.calledWithExactly('refreshPage'), 'refresh page event is triggered');

		assert.ok(
			transitionStub.calledWithExactly('purchase_orders', {
				queryParams: { filter: 'active' },
			}),
			'Transition to route with correct query params'
		);
	});

	test('Query parameters should reset to defaults correctly', async function (assert) {
		// Set query parameter values
		controller.setProperties({
			dir: 'asc',
			page: 3,
			sort_by: 'name',
		});
		controller.setFilter(null);
		// Reset to defaults
		await controller.resetQPToDefaults();
		assert.strictEqual(controller.dir, 'asc', 'dir is reset to default');
		assert.strictEqual(controller.page, 3, 'page is reset to default');
		assert.strictEqual(controller.sort_by, 'name', 'sort_by is reset to default');
	});
});

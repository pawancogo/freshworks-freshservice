import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import sinon from 'sinon';

module('Integration | Component | app-components/associate-ci-modal/d42-associate-table', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	const LOCAL_STORAGE_KEY = 'fs-d42-saved-columns-test-account-123';

	hooks.beforeEach(function () {
		stubCurrentAccount({ id: 'test-account-123' });
		stubCurrentUser({ userId: 999 });
	});

	hooks.afterEach(function () {
		// Clean up localStorage after each test
		localStorage.removeItem(LOCAL_STORAGE_KEY);
	});

	// Helper to create mock component
	function createMockComponent(owner, argsOverrides = {}) {
		const ComponentClass = owner.factoryFor('component:app-components/associate-ci-modal/d42-associate-table').class;
		const component = Object.create(ComponentClass.prototype);
		
		component.currentAccount = owner.lookup('service:current-account');
		component.currentUser = owner.lookup('service:current-user');
		
		const defaultArgs = {
			requester: { id: 1, name: 'Test User' },
			associatedCisAndServicesIds: { devices: [], assets: [], resources: [], services: [] },
			closeAssetModal: sinon.stub(),
			updateSelectedIds: sinon.stub(),
			...argsOverrides
		};
		
		Object.defineProperty(component, 'args', { 
			get: () => defaultArgs, 
			enumerable: true, 
			configurable: true 
		});
		
		return component;
	}

	test('getLocalStorageKey should return account-based key', function (assert) {
		const component = createMockComponent(this.owner);
		
		const key = component.getLocalStorageKey.bind(component)();
		
		assert.equal(key, 'fs-d42-saved-columns-test-account-123', 'Returns correct localStorage key');
	});

	test('d42TableProps should return correct props for default (tickets) mode', function (assert) {
		const component = createMockComponent(this.owner, {
			requester: { id: 42, name: 'Jane Doe' },
			associatedCisAndServicesIds: { devices: [1, 2], assets: [], resources: [], services: [3] }
		});
		
		const props = component.d42TableProps;
		
		assert.deepEqual(props.selectedRecords, { devices: [1, 2], assets: [], resources: [], services: [3] }, 'Has selectedRecords');
		assert.true(props.includeRequesterTab, 'Has includeRequesterTab true');
		assert.equal(props.accountId, 'test-account-123', 'Has accountId');
		assert.deepEqual(props.requesterDetails, { id: 42, name: 'Jane Doe', isCurrentUser: false }, 'Has requesterDetails');
	});

	test('d42TableProps should set includeRequesterTab false when requester is absent', function (assert) {
		const component = createMockComponent(this.owner, {
			requester: undefined,
			associatedCisAndServicesIds: { devices: [], assets: [], resources: [], services: [] }
		});

		const props = component.d42TableProps;

		assert.false(props.includeRequesterTab, 'includeRequesterTab is false when requester is falsy');
		assert.notOk(props.requesterDetails, 'requesterDetails is not set');
	});

	test('d42TableProps should return PO-specific props when isFromPO is true', function (assert) {
		const component = createMockComponent(this.owner, {
			isFromPO: true,
			selectedItem: { id: 123, name: 'Test Item' }
		});
		
		const props = component.d42TableProps;
		
		assert.false(props.includeRequesterTab, 'includeRequesterTab is false for PO');
		assert.true(props.isFromPO, 'Has isFromPO true');
		assert.deepEqual(props.selectedItem, { id: 123, name: 'Test Item' }, 'Has selectedItem');
		assert.true(props.hideTabs, 'Has hideTabs true');
		assert.true(props.hideDropdown, 'Has hideDropdown true');
	});

	test('d42TableProps should return contract-specific props when isFromContracts is true', function (assert) {
		const component = createMockComponent(this.owner, {
			isFromContracts: true
		});
		
		const props = component.d42TableProps;
		
		assert.false(props.includeRequesterTab, 'includeRequesterTab is false for contracts');
		assert.true(props.hideTabs, 'Has hideTabs true');
		assert.false(props.hideDropdown, 'Has hideDropdown false');
		assert.notOk(props.sendSelectedAsRecord, 'sendSelectedAsRecord not set by default');
	});

	test('d42TableProps should include sendSelectedAsRecord for contracts when specified', function (assert) {
		const component = createMockComponent(this.owner, {
			isFromContracts: true,
			sendSelectedAsRecord: true
		});
		
		const props = component.d42TableProps;
		
		assert.true(props.sendSelectedAsRecord, 'Has sendSelectedAsRecord true');
		assert.true(props.hideTabs, 'Has hideTabs true');
	});

	// ============ individualMessageCallBack Tests ============
	test('individualMessageCallBack handles closeAssociationView action', function (assert) {
		const closeAssetModalStub = sinon.stub();
		const component = createMockComponent(this.owner, { closeAssetModal: closeAssetModalStub });
		
		component.individualMessageCallBack.bind(component)({ action: 'closeAssociationView' });
		
		assert.ok(closeAssetModalStub.calledOnce, 'closeAssetModal called');
	});

	test('individualMessageCallBack handles selectedRecords action', function (assert) {
		const updateSelectedIdsStub = sinon.stub();
		const component = createMockComponent(this.owner, { updateSelectedIds: updateSelectedIdsStub });
		
		const eventData = {
			action: 'selectedRecords',
			payload: {
				ids: ['id-1', 'id-2'],
				entity: 'devices'
			}
		};
		
		component.individualMessageCallBack.bind(component)(eventData);
		
		assert.ok(updateSelectedIdsStub.calledOnce, 'updateSelectedIds called');
		assert.ok(updateSelectedIdsStub.calledWith(['id-1', 'id-2'], 'devices'), 'Called with correct ids and entity');
	});

	test('individualMessageCallBack handles columnCustomized action', function (assert) {
		const component = createMockComponent(this.owner);
		
		const eventData = {
			action: 'columnCustomized',
			payload: {
				entity: 'device',
				columns: ['col1', 'col2', 'col3']
			}
		};
		
		component.individualMessageCallBack.bind(component)(eventData);
		
		const storedValue = localStorage.getItem(LOCAL_STORAGE_KEY);
		const parsed = JSON.parse(storedValue);
		
		assert.deepEqual(parsed.devices, ['col1', 'col2', 'col3'], 'Columns saved to localStorage with pluralized entity key');
	});

	test('individualMessageCallBack merges with existing localStorage config', function (assert) {
		const component = createMockComponent(this.owner);
		
		// Pre-populate localStorage
		localStorage.setItem(LOCAL_STORAGE_KEY, JSON.stringify({ assets: ['existing1', 'existing2'] }));
		
		const eventData = {
			action: 'columnCustomized',
			payload: {
				entity: 'device',
				columns: ['new1', 'new2']
			}
		};
		
		component.individualMessageCallBack.bind(component)(eventData);
		
		const storedValue = localStorage.getItem(LOCAL_STORAGE_KEY);
		const parsed = JSON.parse(storedValue);
		
		assert.deepEqual(parsed.assets, ['existing1', 'existing2'], 'Existing config preserved');
		assert.deepEqual(parsed.devices, ['new1', 'new2'], 'New columns added');
	});

	test('individualMessageCallBack handles missing callbacks gracefully', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:app-components/associate-ci-modal/d42-associate-table').class;
		const component = Object.create(ComponentClass.prototype);
		
		component.currentAccount = this.owner.lookup('service:current-account');
		
		// No callbacks provided
		Object.defineProperty(component, 'args', { 
			get: () => ({}), 
			enumerable: true, 
			configurable: true 
		});
		
		// Should not throw
		component.individualMessageCallBack.bind(component)({ action: 'closeAssociationView' });
		component.individualMessageCallBack.bind(component)({ 
			action: 'selectedRecords', 
			payload: { ids: [], entity: 'devices' } 
		});
		
		assert.ok(true, 'Does not throw when callbacks are missing');
	});
});
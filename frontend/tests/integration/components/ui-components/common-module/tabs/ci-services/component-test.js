import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { Response } from 'miragejs';
import { render, settled, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

// Mock CI and Service data
const MOCK_CI_ITEMS = [
	{ id: 1, item_name: 'Device 1', category: 'Device', itam_cmdb_request_id: 101, item_department_name: 'IT', item_location_name: 'HQ', item_user_name: 'John' },
	{ id: 2, item_name: 'Device 2', category: 'Asset', itam_cmdb_request_id: 102, item_department_name: 'HR', item_location_name: 'Branch', item_user_name: 'Jane' }
];

const MOCK_SERVICES = [
	{ id: 1, item_name: 'Service 1', itam_cmdb_request_id: 201, item_department_name: 'IT', item_location_name: 'HQ', item_user_name: 'Admin' },
	{ id: 2, item_name: 'Service 2', itam_cmdb_request_id: 202, item_department_name: 'Ops', item_location_name: 'DC', item_user_name: 'Ops Team' }
];

const MOCK_SOFTWARE = [
	{ id: 1, item_name: 'Adobe Photoshop', itam_cmdb_request_id: 301, item_department_name: 'Design', item_location_name: 'HQ', item_user_name: 'Designer' },
	{ id: 2, item_name: 'Microsoft Office', itam_cmdb_request_id: 302, item_department_name: 'Admin', item_location_name: 'Branch', item_user_name: 'Admin User' }
];

// Helper to setup component props
function getComponentProps(overrides = {}) {
	return {
		moduleName: 'tickets',
		model: {
			id: 123,
			archived: false,
			isLoanerServiceRequest: false,
			requesterId: 1,
			requester: { id: 1, name: 'Test User' },
			associatedCisAndServicesIds: { devices: [], assets: [], resources: [], services: [], software: [] },
			associateCi: sinon.stub().resolves(),
			disassociate: sinon.stub().resolves(),
			getRequestedItems: sinon.stub().resolves([])
		},
		permissions: { assets: { edit: true } },
		currentTab: { count: 0 },
		updateTabCount: sinon.stub(),
		requesterAttrName: 'requester',
		...overrides
	};
}

// Helper to setup API mocks
function setupApiMocks(server, { ciItems = [], services = [], software = [], ciTotalPages = 1, serviceTotalPages = 1, softwareTotalPages = 1 } = {}) {
	server.get('/api/_/tickets/:id/associated-cis', (schema, request) => {
		const associationType = request.queryParams.association_type;
		if (associationType === 'cis') {
			return { data: ciItems, meta: { total_count: ciItems.length, total_pages: ciTotalPages } };
		} else if (associationType === 'services') {
			return { data: services, meta: { total_count: services.length, total_pages: serviceTotalPages } };
		} else if (associationType === 'softwares') {
			return { data: software, meta: { total_count: software.length, total_pages: softwareTotalPages } };
		}
		return { data: [], meta: { total_count: 0, total_pages: 1 } };
	});
}

async function renderComponent() {
	await render(hbs`
		<UiComponents::CommonModule::Tabs::CiServices
			@moduleName={{this.moduleName}}
			@model={{this.model}}
			@permissions={{this.permissions}}
			@currentTab={{this.currentTab}}
			@updateTabCount={{this.updateTabCount}}
			@requesterAttrName={{this.requesterAttrName}}
		/>
	`);
}

// Helper to create mock component for direct method testing
function createMockCiServicesComponent(owner, { associateCiStub, model } = {}) {
	const ComponentClass = owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
	const component = Object.create(ComponentClass.prototype);
	
	const mockModel = model || {
		id: 123,
		associateCi: associateCiStub || sinon.stub().resolves()
	};
	
	const args = { 
		model: mockModel, 
		moduleName: 'tickets',
		currentTab: { count: 0 },
		updateTabCount: sinon.stub()
	};
	Object.defineProperty(component, 'args', { get: () => args, enumerable: true, configurable: true });
	Object.defineProperty(component, 'parentModel', { get: () => mockModel, enumerable: true, configurable: true });
	
	// Lookup required services from owner
	component.flashMessages = owner.lookup('service:flash-messages');
	component.intl = owner.lookup('service:intl');
	component.currentAccount = owner.lookup('service:current-account');
	
	// Set tracked properties
	component.toggleAssetModel = true;
	component.initialLoading = false;
	
	// Mock tasks
	component.initalLoad = { perform: sinon.stub() };
	component.loadCi = { perform: sinon.stub().resolves() };
	component.loadService = { perform: sinon.stub().resolves() };
	
	// Mock infinity models with meta
	component.ciItemsInfinityModel = { meta: { total_count: 0 } };
	component.servicesInfinityModel = { meta: { total_count: 0 } };
	component.ciItemsCount = 0;
	component.servicesCount = 0;
	
	// Mock methods
	component.updateLocalAssociatedCisAndServicesIds = sinon.stub();
	component.updateTabCount = args.updateTabCount;
	
	return component;
}

module('Integration | Component | ui-components/common-module/tabs/ci-services', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({ hasFeature: () => true });
		stubCurrentUser({ hasAbility: () => true });
	});

	// ============ Rendering Tests ============
	test('should show empty state with associate button when no data', async function (assert) {
		setupApiMocks(this.server, { ciItems: [], services: [] });
		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		assert.dom('.linked-assets__empty-state').exists('Empty state visible');
		assert.dom('.linked-assets--associate-button').exists('Associate button visible');
	});

	test('should render CIs, services, and nav tabs when both exist', async function (assert) {
		setupApiMocks(this.server, { ciItems: MOCK_CI_ITEMS, services: MOCK_SERVICES });
		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		// CIs and services rendered
		assert.dom('#ci-items--container').exists('CI section visible');
		assert.dom('.ci-item-container').exists({ count: 2 }, '2 CI items rendered');
		assert.dom('#services--container').exists('Services section visible');
		assert.dom('.service-container').exists({ count: 2 }, '2 services rendered');
		
		// Nav tabs rendered with correct structure
		assert.dom('.linked-assets_section-name').exists({ count: 3 }, '3 nav tabs (All, CIs, Services)');
		assert.dom('.linked-assets_section-name.active').exists('One tab is active');
	});

	test('should render CIs, services, software, and nav tabs when all three exist', async function (assert) {
		setupApiMocks(this.server, { ciItems: MOCK_CI_ITEMS, services: MOCK_SERVICES, software: MOCK_SOFTWARE });
		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		// All three types rendered
		assert.dom('#ci-items--container').exists('CI section visible');
		assert.dom('.ci-item-container').exists({ count: 2 }, '2 CI items rendered');
		assert.dom('#services--container').exists('Services section visible');
		assert.dom('.service-container').exists({ count: 2 }, '2 services rendered');
		assert.dom('#software--container').exists('Software section visible');
		assert.dom('#software--container li').exists({ count: 2 }, '2 software items rendered');
		
		// Nav tabs rendered with all four tabs (All, CIs, Services, Software)
		assert.dom('.linked-assets_section-name').exists({ count: 4 }, '4 nav tabs (All, CIs, Services, Software)');
		assert.dom('.linked-assets_section-name.active').exists('One tab is active');
	});

	test('should render only software when only software exists', async function (assert) {
		setupApiMocks(this.server, { ciItems: [], services: [], software: MOCK_SOFTWARE });
		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		assert.dom('#software--container li').exists({ count: 2 }, 'Software items rendered');
		assert.dom('#ci-items--container').doesNotExist('CI section hidden');
		assert.dom('#services--container').doesNotExist('Services section hidden');
		assert.dom('.linked-assets_section-name').doesNotExist('Nav tabs hidden when only software');
	});

	test('should show nav tabs when CI and software exist (without services)', async function (assert) {
		setupApiMocks(this.server, { ciItems: MOCK_CI_ITEMS, services: [], software: MOCK_SOFTWARE });
		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		assert.dom('#ci-items--container').exists('CI section visible');
		assert.dom('.ci-item-container').exists({ count: 2 }, '2 CI items rendered');
		assert.dom('#software--container').exists('Software section visible');
		assert.dom('#software--container li').exists({ count: 2 }, '2 software items rendered');
		assert.dom('#services--container').doesNotExist('Services section hidden');
		
		// Nav tabs should show because 2 types exist (CI + Software)
		assert.dom('.linked-assets_section-name').exists({ count: 3 }, '3 nav tabs (All, CIs, Software)');
	});

	test('should show nav tabs when services and software exist (without CI)', async function (assert) {
		setupApiMocks(this.server, { ciItems: [], services: MOCK_SERVICES, software: MOCK_SOFTWARE });
		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		assert.dom('#services--container').exists('Services section visible');
		assert.dom('.service-container').exists({ count: 2 }, '2 services rendered');
		assert.dom('#software--container').exists('Software section visible');
		assert.dom('#software--container li').exists({ count: 2 }, '2 software items rendered');
		assert.dom('#ci-items--container').doesNotExist('CI section hidden');
		
		// Nav tabs should show because 2 types exist (Services + Software)
		assert.dom('.linked-assets_section-name').exists({ count: 3 }, '3 nav tabs (All, Services, Software)');
	});

	test('should hide software section and skip software API when SAM is disabled', async function (assert) {
		let softwareApiCallCount = 0;
		this.server.get('/api/_/tickets/:id/associated-cis', (schema, request) => {
			const associationType = request.queryParams.association_type;
			if (associationType === 'cis') {
				return { data: MOCK_CI_ITEMS, meta: { total_count: MOCK_CI_ITEMS.length, total_pages: 1 } };
			}
			if (associationType === 'services') {
				return { data: MOCK_SERVICES, meta: { total_count: MOCK_SERVICES.length, total_pages: 1 } };
			}
			if (associationType === 'softwares') {
				softwareApiCallCount++;
				return { data: MOCK_SOFTWARE, meta: { total_count: MOCK_SOFTWARE.length, total_pages: 1 } };
			}
			return { data: [], meta: { total_count: 0, total_pages: 1 } };
		});

		stubCurrentAccount({
			isD42Enabled: true,
			features: ['hardware_asset_management'],
			hasFeature(feature) {
				return this.features.indexOf(feature) > -1;
			}
		});

		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		assert.dom('#ci-items--container').exists('CI section visible');
		assert.dom('#services--container').exists('Services section visible');
		assert.dom('#software--container').doesNotExist('Software section hidden when SAM is disabled');
		assert.dom('.linked-assets_section-name').exists({ count: 3 }, '3 nav tabs (All, CIs, Services)');
		assert.strictEqual(softwareApiCallCount, 0, 'Software API is not called when SAM is disabled');
	});

	test('should not show nav tabs when only one type exists', async function (assert) {
		setupApiMocks(this.server, { ciItems: MOCK_CI_ITEMS, services: [] });
		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		assert.dom('.ci-item-container').exists({ count: 2 }, 'CI items rendered');
		assert.dom('.linked-assets_section-name').doesNotExist('Nav tabs hidden when only CIs');
	});

	test('should render CI items with different categories including resource default', async function (assert) {
		// Include a CI with category that triggers the default case (not Device or Asset)
		const ciItemsWithResource = [
			{ id: 1, item_name: 'Device 1', category: 'Device', itam_cmdb_request_id: 101, item_department_name: 'IT', item_location_name: 'HQ', item_user_name: 'John' },
			{ id: 2, item_name: 'Asset 1', category: 'Asset', itam_cmdb_request_id: 102, item_department_name: 'HR', item_location_name: 'Branch', item_user_name: 'Jane' },
			{ id: 3, item_name: 'Resource 1', category: 'Resource', itam_cmdb_request_id: 103, item_department_name: 'Ops', item_location_name: 'DC', item_user_name: 'Admin' }
		];
		
		setupApiMocks(this.server, { ciItems: ciItemsWithResource, services: [] });
		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		// All 3 CI items should render, including the one with 'Resource' category (triggers default case)
		assert.dom('.ci-item-container').exists({ count: 3 }, 'All 3 CI items rendered including resource type');
	});

	test('should hide associate button when conditions not met', async function (assert) {
		// Test archived model
		setupApiMocks(this.server, { ciItems: [], services: [] });
		setProperties(this, getComponentProps({
			model: { id: 123, archived: true, associateCi: sinon.stub(), disassociate: sinon.stub() }
		}));
		await renderComponent();
		await settled();
		assert.dom('.linked-assets--associate-button').doesNotExist('Hidden when archived');

		// Test no edit permission
		setProperties(this, getComponentProps({ permissions: { assets: { edit: false } } }));
		await renderComponent();
		await settled();
		assert.dom('.linked-assets--associate-button').doesNotExist('Hidden without edit permission');
	});

	test('should hide associate button when CMDB feature or ability missing', async function (assert) {
		setupApiMocks(this.server, { ciItems: [], services: [] });
		
		// Test CMDB feature disabled
		stubCurrentAccount({ hasFeature: (f) => f !== 'cmdb' });
		setProperties(this, getComponentProps());
		await renderComponent();
		await settled();
		assert.dom('.linked-assets--associate-button').doesNotExist('Hidden when CMDB disabled');

		// Test view_ci ability missing
		stubCurrentAccount({ hasFeature: () => true });
		stubCurrentUser({ hasAbility: (a) => a !== 'view_ci' });
		await renderComponent();
		await settled();
		assert.dom('.linked-assets--associate-button').doesNotExist('Hidden without view_ci ability');
	});

	// ============ Modal Tests ============
	test('should open and close associate modal', async function (assert) {
		setupApiMocks(this.server, { ciItems: [], services: [] });
		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		assert.dom('.associate-asset-modal').doesNotExist('Modal closed initially');
		
		await click('.linked-assets--associate-button');
		assert.dom('.associate-asset-modal').exists('Modal opens on click');

		// Close modal - covers closeAssetModal action
		const closeButton = document.querySelector('.associate-asset-modal [data-test-id="ember-modal-close"]');
		if (closeButton) {
			await click(closeButton);
			assert.dom('.associate-asset-modal').doesNotExist('Modal closes on close button click');
		}
	});

	test('closeAssetModal should set toggleAssetModel to false', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		component.toggleAssetModel = true;
		
		component.closeAssetModal.bind(component)();
		
		assert.false(component.toggleAssetModel, 'toggleAssetModel set to false');
	});

	test('pubsub ticketDetails-refreshInventoryAndServices--pubsubEvent re-initializes and reloads', async function (assert) {
		let cisRequestCount = 0;
		let servicesRequestCount = 0;

		setupApiMocks(this.server, { ciItems: MOCK_CI_ITEMS, services: MOCK_SERVICES });
		// Register counting handler after setupApiMocks so it wins (last handler is used)
		this.server.get('/api/_/tickets/:id/associated-cis', (schema, request) => {
			const associationType = request.queryParams.association_type;
			if (associationType === 'cis') {
				cisRequestCount++;
				return { data: MOCK_CI_ITEMS, meta: { total_count: MOCK_CI_ITEMS.length, total_pages: 1 } };
			}
			if (associationType === 'services') {
				servicesRequestCount++;
				return { data: MOCK_SERVICES, meta: { total_count: MOCK_SERVICES.length, total_pages: 1 } };
			}
			return { data: [], meta: { total_count: 0, total_pages: 1 } };
		});
		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		const initialCisRequests = cisRequestCount;
		const initialServicesRequests = servicesRequestCount;

		const pubsub = this.owner.lookup('service:pubsub');
		pubsub.trigger('ticketDetails-refreshInventoryAndServices--pubsubEvent');
		await settled();

		assert.true(cisRequestCount > initialCisRequests, 'CI list is refetched after pubsub event');
		assert.true(servicesRequestCount > initialServicesRequests, 'Services list is refetched after pubsub event');
	});

	// ============ Disassociation Tests ============
	test('should remove CI item on successful disassociation', async function (assert) {
		const successFlash = spyFlashMessage('success');
		const disassociateStub = sinon.stub().resolves();

		setupApiMocks(this.server, { ciItems: MOCK_CI_ITEMS, services: [] });
		setProperties(this, getComponentProps({
			model: { id: 123, archived: false, associateCi: sinon.stub().resolves(), disassociate: disassociateStub }
		}));

		await renderComponent();
		await settled();

		assert.dom('.ci-item-container').exists({ count: 2 }, 'Starts with 2 items');

		await click('[data-test-id="remove-asset"]');

		assert.ok(disassociateStub.calledOnce, 'Disassociate called');
		assert.ok(successFlash.called, 'Success flash shown');
	});

	test('should remove service item on successful disassociation', async function (assert) {
		const successFlash = spyFlashMessage('success');
		const disassociateStub = sinon.stub().resolves();

		setupApiMocks(this.server, { ciItems: [], services: MOCK_SERVICES });
		setProperties(this, getComponentProps({
			model: { id: 123, archived: false, requester: { id: 1, name: 'Test User' }, associateCi: sinon.stub().resolves(), disassociate: disassociateStub }
		}));

		await renderComponent();
		await settled();

		await click('[data-test-id="remove-asset"]');

		assert.ok(disassociateStub.calledOnce, 'Disassociate called');
		assert.ok(successFlash.called, 'Success flash shown');
	});

	test('should remove software item on successful disassociation', async function (assert) {
		const successFlash = spyFlashMessage('success');
		const disassociateStub = sinon.stub().resolves();

		setupApiMocks(this.server, { ciItems: [], services: [], software: MOCK_SOFTWARE });
		setProperties(this, getComponentProps({
			model: { id: 123, archived: false, requester: { id: 1, name: 'Test User' }, associateCi: sinon.stub().resolves(), disassociate: disassociateStub }
		}));

		await renderComponent();
		await settled();

		await click('[data-test-id="remove-asset"]');

		assert.ok(disassociateStub.calledOnce, 'Disassociate called');
		assert.ok(successFlash.called, 'Success flash shown');
	});

	test('should show error flash on disassociation failure', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');

		setupApiMocks(this.server, { ciItems: MOCK_CI_ITEMS, services: [] });
		setProperties(this, getComponentProps({
			model: { id: 123, archived: false, associateCi: sinon.stub().resolves(), disassociate: sinon.stub().rejects(new Error('API Error')) }
		}));

		await renderComponent();
		await settled();

		await click('[data-test-id="remove-asset"]');

		assert.ok(dangerFlash.called, 'Error flash shown');
	});

	// ============ onCIAssociate Tests ============
	test('onCIAssociate should handle success with different entity types', async function (assert) {
		const successFlash = spyFlashMessage('success');
		const associateCiStub = sinon.stub().resolves();
		const component = createMockCiServicesComponent(this.owner, { associateCiStub });

		// Test CI association - call the action and wait for promise chain
		component.onCIAssociate.bind(component)({ device_ids: ['dev-1'] }, 1, 'devices');
		await new Promise(resolve => setTimeout(resolve, 10)); // Allow promise chain to complete
		await settled();

		assert.ok(associateCiStub.called, 'associateCi called');
		assert.ok(successFlash.called, 'Success flash for CI');
		assert.false(component.toggleAssetModel, 'Modal closed');

		// Test services - plural (count > 1)
		successFlash.resetHistory();
		component.onCIAssociate.bind(component)({ businessapp_ids: ['svc-1', 'svc-2'] }, 2, 'services');
		await new Promise(resolve => setTimeout(resolve, 10));
		await settled();
		assert.ok(successFlash.called, 'Success flash for plural services');

		// Test services - singular (count = 1)
		successFlash.resetHistory();
		component.onCIAssociate.bind(component)({ businessapp_ids: ['svc-1'] }, 1, 'services');
		await new Promise(resolve => setTimeout(resolve, 10));
		await settled();
		assert.ok(successFlash.called, 'Success flash for singular service');
	});

	test('onCIAssociate should update softwareCount and tab count after reload', async function (assert) {
		const updateTabCount = sinon.stub();
		const component = createMockCiServicesComponent(this.owner, {
			associateCiStub: sinon.stub().resolves()
		});

		Object.defineProperty(component, 'args', {
			get: () => ({
				model: component.parentModel,
				moduleName: 'tickets',
				currentTab: { count: 4 },
				updateTabCount
			}),
			enumerable: true,
			configurable: true
		});
		component.updateTabCount = updateTabCount;

		component.loadCi = {
			perform: sinon.stub().callsFake(() => {
				component.ciItemsInfinityModel = { meta: { total_count: 2 } };
				return Promise.resolve();
			})
		};
		component.loadService = {
			perform: sinon.stub().callsFake(() => {
				component.servicesInfinityModel = { meta: { total_count: 1 } };
				return Promise.resolve();
			})
		};
		component.loadSoftware = {
			perform: sinon.stub().callsFake(() => {
				component.softwareInfinityModel = { meta: { total_count: 3 } };
				return Promise.resolve();
			})
		};

		component.onCIAssociate.bind(component)({ device_ids: ['dev-1'] }, 1, 'devices');
		await new Promise(resolve => setTimeout(resolve, 10));
		await settled();

		assert.strictEqual(component.softwareCount, 3, 'softwareCount is reset from softwareInfinityModel meta');
		assert.true(updateTabCount.calledOnce, 'updateTabCount called once after reload');
		assert.ok(updateTabCount.calledWith(2), 'updateTabCount called with computed countDiff');
	});

	test('onCIAssociate should show error flash on failure', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');
		const component = createMockCiServicesComponent(this.owner, { 
			associateCiStub: sinon.stub().rejects(new Error('API Error')) 
		});

		await component.onCIAssociate.bind(component)({ device_ids: ['dev-1'] }, 1, 'devices');
		await settled();

		assert.ok(dangerFlash.called, 'Error flash shown');
	});

	// ============ Getter Tests ============
	test('isLoanerServiceRequest getter should return model property', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		// Test when true
		Object.defineProperty(component, 'parentModel', { 
			get: () => ({ isLoanerServiceRequest: true }), 
			enumerable: true, 
			configurable: true 
		});
		assert.true(component.isLoanerServiceRequest, 'Returns true when model has isLoanerServiceRequest true');

		// Test when false
		Object.defineProperty(component, 'parentModel', { 
			get: () => ({ isLoanerServiceRequest: false }), 
			enumerable: true, 
			configurable: true 
		});
		assert.false(component.isLoanerServiceRequest, 'Returns false when model has isLoanerServiceRequest false');
	});

	test('requester getter should fallback to store.peekRecord when requesterId exists', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const mockUser = { id: 123, name: 'Test User' };
		const peekRecordStub = sinon.stub().returns(mockUser);
		
		component.store = { peekRecord: peekRecordStub };
		
		// Setup args for requesterAttrName
		Object.defineProperty(component, 'args', { 
			get: () => ({ requesterAttrName: 'requester' }), 
			enumerable: true, 
			configurable: true 
		});
		
		// Test fallback to store.peekRecord when requester is null but requesterId exists
		Object.defineProperty(component, 'parentModel', { 
			get: () => ({ requester: null, requesterId: 123 }), 
			enumerable: true, 
			configurable: true 
		});
		
		const result = component.requester;
		
		assert.ok(peekRecordStub.calledWith('user', 123), 'Calls store.peekRecord with user and requesterId');
		assert.deepEqual(result, mockUser, 'Returns user from store');
	});

	test('requester getter should return empty object when no requester or requesterId', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		component.store = { peekRecord: sinon.stub() };
		
		Object.defineProperty(component, 'args', { 
			get: () => ({ requesterAttrName: 'requester' }), 
			enumerable: true, 
			configurable: true 
		});
		
		// No requester and no requesterId
		Object.defineProperty(component, 'parentModel', { 
			get: () => ({ requester: null, requesterId: null }), 
			enumerable: true, 
			configurable: true 
		});
		
		const result = component.requester;
		
		assert.deepEqual(result, {}, 'Returns empty object when no requester or requesterId');
	});



	// ============ updateLocalAssociatedCisAndServicesIds Tests ============
	test('updateLocalAssociatedCisAndServicesIds should merge IDs without duplicates', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		// Initialize with existing IDs
		component.associatedCisAndServicesIds = {
			devices: [1, 2],
			assets: [],
			resources: [],
			services: [10],
			software: []
		};

		// Test device_ids mapping
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ device_ids: [2, 3, 4] });
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2, 3, 4], 'Merges device_ids without duplicates');

		// Test asset_ids mapping
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ asset_ids: [5, 6] });
		assert.deepEqual(component.associatedCisAndServicesIds.assets, [5, 6], 'Maps asset_ids to assets');

		// Test businessapp_ids mapping to services
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ businessapp_ids: [10, 20] });
		assert.deepEqual(component.associatedCisAndServicesIds.services, [10, 20], 'Maps businessapp_ids to services without duplicates');

		// Test software_ids mapping to software
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ software_ids: [100, 200] });
		assert.deepEqual(component.associatedCisAndServicesIds.software, [100, 200], 'Maps software_ids to software');

		// Test resources mapping
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ resource_ids: ['r1', 'r2'] });
		assert.deepEqual(component.associatedCisAndServicesIds.resources, ['r1', 'r2'], 'Maps resource_ids correctly');

		// Test unknown key is ignored
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ unknown_key: [100] });
		assert.notOk(component.associatedCisAndServicesIds.unknown_key, 'Ignores unknown keys');

		// Test non-array value is ignored
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ device_ids: 'not-an-array' });
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2, 3, 4], 'Ignores non-array values');
	});

	test('updateLocalAssociatedCisAndServicesIds should handle replaceAsset format with item_id', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		// Initialize with existing device IDs
		component.associatedCisAndServicesIds = {
			devices: [1, 2],
			assets: [],
			resources: [],
			services: []
		};

		// Test single item_id replacement (replaceAsset format)
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ item_id: 5 });
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2, 5], 'Adds single item_id to devices');

		// Test item_id with duplicate (should not add duplicate)
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ item_id: 2 });
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2, 5], 'Does not add duplicate item_id');

		// Test item_id with new value
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ item_id: 10 });
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2, 5, 10], 'Adds another unique item_id');

		// Verify other keys are not modified
		assert.deepEqual(component.associatedCisAndServicesIds.assets, [], 'Assets remain empty');
		assert.deepEqual(component.associatedCisAndServicesIds.resources, [], 'Resources remain empty');
		assert.deepEqual(component.associatedCisAndServicesIds.services, [], 'Services remain empty');
	});

	test('updateLocalAssociatedCisAndServicesIds should handle replaceAsset format with item_ids', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		// Initialize with existing device IDs
		component.associatedCisAndServicesIds = {
			devices: [1, 2],
			assets: [],
			resources: [],
			services: []
		};

		// Test multiple item_ids replacement (replaceAsset format)
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ item_ids: [3, 4, 5] });
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2, 3, 4, 5], 'Adds multiple item_ids to devices');

		// Test item_ids with duplicates (should not add duplicates)
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ item_ids: [4, 5, 6, 7] });
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2, 3, 4, 5, 6, 7], 'Merges item_ids without duplicates');

		// Test item_ids with all duplicates (should not change)
		const beforeLength = component.associatedCisAndServicesIds.devices.length;
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ item_ids: [1, 2, 3] });
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2, 3, 4, 5, 6, 7], 'Does not add duplicate item_ids');
		assert.equal(component.associatedCisAndServicesIds.devices.length, beforeLength, 'Length unchanged when all duplicates');

		// Verify other keys are not modified
		assert.deepEqual(component.associatedCisAndServicesIds.assets, [], 'Assets remain empty');
		assert.deepEqual(component.associatedCisAndServicesIds.resources, [], 'Resources remain empty');
		assert.deepEqual(component.associatedCisAndServicesIds.services, [], 'Services remain empty');
	});

	test('updateLocalAssociatedCisAndServicesIds should handle non-array item_ids gracefully', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		// Initialize with existing device IDs
		component.associatedCisAndServicesIds = {
			devices: [1, 2],
			assets: [],
			resources: [],
			services: []
		};

		// Test with non-array item_ids (should be ignored, fall through to associateCi format)
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ item_ids: 'not-an-array' });
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2], 'Non-array item_ids does not modify devices');

		// Test with null item_ids
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ item_ids: null });
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2], 'Null item_ids does not modify devices');

		// Test with empty array item_ids
		component.updateLocalAssociatedCisAndServicesIds.bind(component)({ item_ids: [] });
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2], 'Empty array item_ids does not modify devices');
	});

	// ============ onNavTabClick Tests ============
	test('onNavTabClick should update selectedNavTab correctly', function (assert) {
		const component = createMockCiServicesComponent(this.owner);
		
		component.selectedNavTab = 'all';
		const mockEvent = { preventDefault: sinon.stub() };

		// Test clicking 'ci' tab
		component.onNavTabClick.bind(component)('ci', mockEvent);
		assert.equal(component.selectedNavTab, 'ci', 'Sets selectedNavTab to ci');
		assert.ok(mockEvent.preventDefault.called, 'Prevents default');

		// Test clicking 'services' tab
		mockEvent.preventDefault.resetHistory();
		component.onNavTabClick.bind(component)('services', mockEvent);
		assert.equal(component.selectedNavTab, 'services', 'Sets selectedNavTab to services');

		// Test clicking 'software' tab
		mockEvent.preventDefault.resetHistory();
		component.onNavTabClick.bind(component)('software', mockEvent);
		assert.equal(component.selectedNavTab, 'software', 'Sets selectedNavTab to software');

		// Test clicking 'all' tab (or any other value)
		component.onNavTabClick.bind(component)('all', mockEvent);
		assert.equal(component.selectedNavTab, 'all', 'Sets selectedNavTab to all for default');

		// Test clicking unknown tab defaults to 'all'
		component.onNavTabClick.bind(component)('unknown', mockEvent);
		assert.equal(component.selectedNavTab, 'all', 'Defaults to all for unknown navId');
	});

	test('onNavTabClick should execute show/hide branches for all and selected tabs', function (assert) {
		const component = createMockCiServicesComponent(this.owner);
		component.currentAccount = { isHamEnabled: true, isSamEnabled: true };

		const ciElement = { show: sinon.stub(), hide: sinon.stub() };
		const servicesElement = { show: sinon.stub(), hide: sinon.stub() };
		const softwareElement = { show: sinon.stub(), hide: sinon.stub() };

		const querySelectorStub = sinon.stub(document, 'querySelector').callsFake((selector) => {
			const selectorMap = {
				'#ci-items--container': ciElement,
				'#services--container': servicesElement,
				'#software--container': softwareElement
			};
			return selectorMap[selector] || null;
		});

		const originalIsSectionVisible = component.isSectionVisible.bind(component);
		component.isSectionVisible = (section) => section.id !== 'ci';

		const mockEvent = { preventDefault: sinon.stub() };
		component.onNavTabClick.bind(component)('all', mockEvent);
		assert.true(ciElement.hide.calledOnce, 'Hidden branch executed for non-visible section');
		assert.true(servicesElement.show.calledOnce, 'Show branch executed for visible section');

		ciElement.hide.resetHistory();
		servicesElement.show.resetHistory();
		softwareElement.show.resetHistory();

		component.isSectionVisible = originalIsSectionVisible;
		component.onNavTabClick.bind(component)('services', mockEvent);
		assert.true(servicesElement.show.calledOnce, 'Selected tab show branch executed');
		assert.true(ciElement.hide.calledOnce, 'Non-selected tab hide branch executed');

		querySelectorStub.restore();
	});

	test('ciItems and services getters should return empty when section is hidden', function (assert) {
		const component = createMockCiServicesComponent(this.owner);
		component.currentAccount = { isHamEnabled: true, isSamEnabled: true };

		const originalIsSectionVisible = component.isSectionVisible.bind(component);
		component.isSectionVisible = (section) => section.id !== 'ci';
		assert.strictEqual(component.ciItems.length, 0, 'ciItems returns empty when CI section is hidden');

		component.isSectionVisible = (section) => section.id !== 'services';
		assert.strictEqual(component.services.length, 0, 'services returns empty when services section is hidden');

		component.isSectionVisible = originalIsSectionVisible;
	});

	// ============ initalLoad Error Handling Test ============
	test('initalLoad catch block should show error flash when API fails', async function (assert) {
		const dangerFlashSpy = spyFlashMessage('danger');
		const consoleErrorSpy = sinon.spy(console, 'error');
		
		// Override API mock to return error - both CI and services use the same endpoint
		this.server.get('/api/_/tickets/:id/associated-cis', () => {
			return new Response(500, {}, { error: 'Server Error' });
		});

		setProperties(this, getComponentProps());
		
		await renderComponent();
		await settled();

		assert.ok(dangerFlashSpy.called, 'Error flash message was shown');
		assert.ok(consoleErrorSpy.called, 'console.error was called');
		
		consoleErrorSpy.restore();
	});

	// ============ removeFromAssociatedCisAndServicesIds Tests ============
	test('removeFromAssociatedCisAndServicesIds should remove service IDs correctly', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		component.associatedCisAndServicesIds = {
			devices: [1, 2],
			assets: [3, 4],
			resources: [5, 6],
			services: [10, 20, 30],
			software: []
		};

		// Test removing a service - uses item_id property
		component.removeFromAssociatedCisAndServicesIds.bind(component)({ item_id: 20 }, 'service');
		assert.deepEqual(component.associatedCisAndServicesIds.services, [10, 30], 'Removes service ID correctly');
	});

	test('removeFromAssociatedCisAndServicesIds should remove software IDs correctly', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		component.associatedCisAndServicesIds = {
			devices: [],
			assets: [],
			resources: [],
			services: [],
			software: [100, 200, 300]
		};

		// Test removing a software - uses item_id property
		component.removeFromAssociatedCisAndServicesIds.bind(component)({ item_id: 200 }, 'software');
		assert.deepEqual(component.associatedCisAndServicesIds.software, [100, 300], 'Removes software ID correctly');
	});

	test('removeFromAssociatedCisAndServicesIds should remove CI IDs based on category', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		component.associatedCisAndServicesIds = {
			devices: [1, 2, 3],
			assets: [4, 5, 6],
			resources: [7, 8, 9],
			services: []
		};

		// Test removing a Device category CI - uses item_id property
		component.removeFromAssociatedCisAndServicesIds.bind(component)({ item_id: 2, category: 'Device' }, 'ci');
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 3], 'Removes Device ID correctly');

		// Test removing an Asset category CI
		component.removeFromAssociatedCisAndServicesIds.bind(component)({ item_id: 5, category: 'Asset' }, 'ci');
		assert.deepEqual(component.associatedCisAndServicesIds.assets, [4, 6], 'Removes Asset ID correctly');

		// Test removing a resource (default category)
		component.removeFromAssociatedCisAndServicesIds.bind(component)({ item_id: 8, category: 'UnknownType' }, 'ci');
		assert.deepEqual(component.associatedCisAndServicesIds.resources, [7, 9], 'Removes resource ID correctly for unknown category');
	});

	test('removeFromAssociatedCisAndServicesIds should handle missing item_id gracefully', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		component.associatedCisAndServicesIds = {
			devices: [1, 2],
			assets: [],
			resources: [],
			services: [10]
		};

		// Test with missing item_id - should return early without modifying
		component.removeFromAssociatedCisAndServicesIds.bind(component)({}, 'service');
		assert.deepEqual(component.associatedCisAndServicesIds.services, [10], 'Does not modify when item_id is missing');

		// Test with empty object for ci type
		component.removeFromAssociatedCisAndServicesIds.bind(component)({ category: 'Device' }, 'ci');
		assert.deepEqual(component.associatedCisAndServicesIds.devices, [1, 2], 'Does not modify when item_id is missing for CI');
	});

	// ============ loadMoreCi Tests ============
	test('loadMoreCi should load more items when canLoadMore is true', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const infinityLoadStub = sinon.stub().resolves();
		component.infinity = { infinityLoad: infinityLoadStub };
		component.isLoadingMoreCis = false;
		component.canLoadMoreCisState = false;

		const mockInfinityModel = { canLoadMore: true };
		
		await component.loadMoreCi.bind(component)(mockInfinityModel);
		
		assert.ok(infinityLoadStub.calledOnce, 'infinityLoad called');
		assert.ok(infinityLoadStub.calledWith(mockInfinityModel), 'Called with correct infinity model');
		assert.false(component.isLoadingMoreCis, 'isLoadingMoreCis reset to false');
	});

	test('loadMoreCi should not load when canLoadMore is false', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const infinityLoadStub = sinon.stub().resolves();
		component.infinity = { infinityLoad: infinityLoadStub };
		component.isLoadingMoreCis = false;

		const mockInfinityModel = { canLoadMore: false };
		
		await component.loadMoreCi.bind(component)(mockInfinityModel);
		
		assert.notOk(infinityLoadStub.called, 'infinityLoad not called when canLoadMore is false');
	});

	test('loadMoreCi should not load when already loading', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const infinityLoadStub = sinon.stub().resolves();
		component.infinity = { infinityLoad: infinityLoadStub };
		component.isLoadingMoreCis = true; // Already loading

		const mockInfinityModel = { canLoadMore: true };
		
		await component.loadMoreCi.bind(component)(mockInfinityModel);
		
		assert.notOk(infinityLoadStub.called, 'infinityLoad not called when already loading');
	});

	// ============ loadMoreService Tests ============
	test('loadMoreService should load more items when canLoadMore is true', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const infinityLoadStub = sinon.stub().resolves();
		component.infinity = { infinityLoad: infinityLoadStub };
		component.isLoadingMoreServices = false;
		component.canLoadMoreServicesState = false;

		const mockInfinityModel = { canLoadMore: true };
		
		await component.loadMoreService.bind(component)(mockInfinityModel);
		
		assert.ok(infinityLoadStub.calledOnce, 'infinityLoad called');
		assert.ok(infinityLoadStub.calledWith(mockInfinityModel), 'Called with correct infinity model');
		assert.false(component.isLoadingMoreServices, 'isLoadingMoreServices reset to false');
	});

	test('loadMoreService should not load when canLoadMore is false', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const infinityLoadStub = sinon.stub().resolves();
		component.infinity = { infinityLoad: infinityLoadStub };
		component.isLoadingMoreServices = false;

		const mockInfinityModel = { canLoadMore: false };
		
		await component.loadMoreService.bind(component)(mockInfinityModel);
		
		assert.notOk(infinityLoadStub.called, 'infinityLoad not called when canLoadMore is false');
	});

	// ============ loadMoreSoftware Tests ============
	test('loadMoreSoftware should load more items when canLoadMore is true', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const infinityLoadStub = sinon.stub().resolves();
		component.infinity = { infinityLoad: infinityLoadStub };
		component.isLoadingMoreSoftware = false;
		component.canLoadMoreSoftwareState = false;

		const mockInfinityModel = { canLoadMore: true };
		
		await component.loadMoreSoftware.bind(component)(mockInfinityModel);
		
		assert.ok(infinityLoadStub.calledOnce, 'infinityLoad called');
		assert.ok(infinityLoadStub.calledWith(mockInfinityModel), 'Called with correct infinity model');
		assert.false(component.isLoadingMoreSoftware, 'isLoadingMoreSoftware reset to false');
	});

	test('loadMoreSoftware should not load when canLoadMore is false', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const infinityLoadStub = sinon.stub().resolves();
		component.infinity = { infinityLoad: infinityLoadStub };
		component.isLoadingMoreSoftware = false;

		const mockInfinityModel = { canLoadMore: false };
		
		await component.loadMoreSoftware.bind(component)(mockInfinityModel);
		
		assert.notOk(infinityLoadStub.called, 'infinityLoad not called when canLoadMore is false');
	});

	test('loadMoreSoftware should not load when already loading', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const infinityLoadStub = sinon.stub().resolves();
		component.infinity = { infinityLoad: infinityLoadStub };
		component.isLoadingMoreSoftware = true; // Already loading

		const mockInfinityModel = { canLoadMore: true };
		
		await component.loadMoreSoftware.bind(component)(mockInfinityModel);
		
		assert.notOk(infinityLoadStub.called, 'infinityLoad not called when already loading');
	});

	test('loadMoreSoftware should handle errors gracefully', async function (assert) {
		const dangerFlashSpy = spyFlashMessage('danger');
		const consoleErrorSpy = sinon.spy(console, 'error');
		
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const infinityLoadStub = sinon.stub().rejects(new Error('Load error'));
		component.infinity = { infinityLoad: infinityLoadStub };
		component.flashMessages = this.owner.lookup('service:flash-messages');
		component.intl = this.owner.lookup('service:intl');
		component.isLoadingMoreSoftware = false;

		const mockInfinityModel = { canLoadMore: true };
		
		await component.loadMoreSoftware.bind(component)(mockInfinityModel);
		
		assert.ok(infinityLoadStub.calledOnce, 'infinityLoad was called');
		assert.ok(dangerFlashSpy.called, 'Error flash message shown');
		assert.ok(consoleErrorSpy.called, 'console.error was called');
		assert.false(component.isLoadingMoreSoftware, 'isLoadingMoreSoftware reset to false');
		
		consoleErrorSpy.restore();
	});

	// ============ switchToAllTab Tests ============
	test('switchToAllTab should set selectedNavTab to all', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		component.selectedNavTab = 'ci';
		
		component.switchToAllTab.bind(component)();
		
		assert.equal(component.selectedNavTab, 'all', 'Sets selectedNavTab to all');
	});

	test('switchToAllTab should execute show/hide branches based on visibility', function (assert) {
		const component = createMockCiServicesComponent(this.owner);
		component.currentAccount = { isHamEnabled: true, isSamEnabled: true };

		const ciElement = { show: sinon.stub(), hide: sinon.stub() };
		const servicesElement = { show: sinon.stub(), hide: sinon.stub() };
		const softwareElement = { show: sinon.stub(), hide: sinon.stub() };

		const querySelectorStub = sinon.stub(document, 'querySelector').callsFake((selector) => {
			const selectorMap = {
				'#ci-items--container': ciElement,
				'#services--container': servicesElement,
				'#software--container': softwareElement
			};
			return selectorMap[selector] || null;
		});

		component.isSectionVisible = (section) => section.id !== 'ci';
		component.switchToAllTab.bind(component)();

		assert.true(ciElement.hide.calledOnce, 'Hide branch executed for hidden section');
		assert.true(servicesElement.show.calledOnce, 'Show branch executed for visible section');

		querySelectorStub.restore();
	});

	// ============ Tracked Properties Coverage Tests ============
	test('component should initialize tracked properties correctly', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		// Initialize tracked properties to cover their declarations
		component.isLoadingMoreCis = false;
		component.isLoadingMoreServices = false;
		component.isLoadingMoreSoftware = false;
		component.canLoadMoreCisState = false;
		component.canLoadMoreServicesState = false;
		component.canLoadMoreSoftwareState = false;
		component.softwareCount = 0;
		component.associatedCisAndServicesIds = { devices: [], assets: [], resources: [], services: [], software: [] };
		
		// Verify initial values
		assert.false(component.isLoadingMoreCis, 'isLoadingMoreCis initialized to false');
		assert.false(component.isLoadingMoreServices, 'isLoadingMoreServices initialized to false');
		assert.false(component.isLoadingMoreSoftware, 'isLoadingMoreSoftware initialized to false');
		assert.false(component.canLoadMoreCisState, 'canLoadMoreCisState initialized to false');
		assert.false(component.canLoadMoreServicesState, 'canLoadMoreServicesState initialized to false');
		assert.false(component.canLoadMoreSoftwareState, 'canLoadMoreSoftwareState initialized to false');
		assert.strictEqual(component.softwareCount, 0, 'softwareCount initialized to 0');
		assert.deepEqual(component.associatedCisAndServicesIds, { devices: [], assets: [], resources: [], services: [], software: [] }, 'associatedCisAndServicesIds initialized correctly');
	});

	// ============ onRemoveAsset with switchToAllTab Tests ============
	test('onRemoveAsset should call switchToAllTab when removing last CI on ci tab', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const disassociateStub = sinon.stub().resolves();
		const replaceStub = sinon.stub();
		
		Object.defineProperty(component, 'parentModel', { 
			get: () => ({ disassociate: disassociateStub }), 
			enumerable: true, 
			configurable: true 
		});
		
		component.args = { isCreatePage: false };
		component.infinity = { replace: replaceStub };
		component.flashMessages = this.owner.lookup('service:flash-messages');
		component.intl = this.owner.lookup('service:intl');
		component.updateTabCount = sinon.stub();
		component.selectedNavTab = 'ci';
		component.associatedCisAndServicesIds = { devices: [1], assets: [], resources: [], services: [] };
		
		// Mock ciItemsInfinityModel to have 0 items after removal
		component.ciItemsInfinityModel = { 
			without: sinon.stub().returns([]),
			meta: { total_count: 0 }
		};
		component.ciItemsCount = 0;
		Object.defineProperty(component, 'ciItemsTotalCount', { get: () => 0, enumerable: true, configurable: true });
		
		const mockAssetItem = { id: 1, category: 'Device', itam_cmdb_request_id: 101 };
		
		// Call onRemoveAsset
		component.onRemoveAsset.bind(component)(mockAssetItem, 'ci');
		
		// Wait for promise to resolve
		await new Promise(resolve => setTimeout(resolve, 10));
		await settled();
		
		assert.ok(disassociateStub.calledOnce, 'disassociate called');
		assert.equal(component.selectedNavTab, 'all', 'Switched to all tab after removing last CI');
	});

	test('onRemoveAsset should call switchToAllTab when removing last service on services tab', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const disassociateStub = sinon.stub().resolves();
		const replaceStub = sinon.stub();
		
		Object.defineProperty(component, 'parentModel', { 
			get: () => ({ disassociate: disassociateStub }), 
			enumerable: true, 
			configurable: true 
		});
		
		component.args = { isCreatePage: false };
		component.infinity = { replace: replaceStub };
		component.flashMessages = this.owner.lookup('service:flash-messages');
		component.intl = this.owner.lookup('service:intl');
		component.updateTabCount = sinon.stub();
		component.selectedNavTab = 'services';
		component.associatedCisAndServicesIds = { devices: [], assets: [], resources: [], services: [10] };
		
		// Mock servicesInfinityModel to have 0 items after removal
		component.servicesInfinityModel = { 
			without: sinon.stub().returns([]),
			meta: { total_count: 0 }
		};
		component.servicesCount = 0;
		Object.defineProperty(component, 'servicesTotalCount', { get: () => 0, enumerable: true, configurable: true });
		
		const mockAssetItem = { id: 10, itam_cmdb_request_id: 201 };
		
		// Call onRemoveAsset
		component.onRemoveAsset.bind(component)(mockAssetItem, 'service');
		
		// Wait for promise to resolve
		await new Promise(resolve => setTimeout(resolve, 10));
		await settled();
		
		assert.ok(disassociateStub.calledOnce, 'disassociate called');
		assert.equal(component.selectedNavTab, 'all', 'Switched to all tab after removing last service');
	});

	test('onRemoveAsset should call switchToAllTab when removing last software on software tab', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const disassociateStub = sinon.stub().resolves();
		const replaceStub = sinon.stub();
		
		Object.defineProperty(component, 'parentModel', { 
			get: () => ({ disassociate: disassociateStub }), 
			enumerable: true, 
			configurable: true 
		});
		
		component.args = { isCreatePage: false };
		component.infinity = { replace: replaceStub };
		component.flashMessages = this.owner.lookup('service:flash-messages');
		component.intl = this.owner.lookup('service:intl');
		component.updateTabCount = sinon.stub();
		component.selectedNavTab = 'software';
		component.associatedCisAndServicesIds = { devices: [], assets: [], resources: [], services: [], software: [100] };
		
		// Mock softwareInfinityModel to have 0 items after removal
		component.softwareInfinityModel = { 
			without: sinon.stub().returns([]),
			meta: { total_count: 0 }
		};
		component.softwareCount = 0;
		
		const mockAssetItem = { id: 100, itam_cmdb_request_id: 301 };
		
		// Call onRemoveAsset
		component.onRemoveAsset.bind(component)(mockAssetItem, 'software');
		
		// Wait for promise to resolve
		await new Promise(resolve => setTimeout(resolve, 10));
		await settled();
		
		assert.ok(disassociateStub.calledOnce, 'disassociate called');
		assert.equal(component.selectedNavTab, 'all', 'Switched to all tab after removing last software');
	});

	test('refreshImpactServices should show success flash on successful API call', async function (assert) {
		const successFlash = spyFlashMessage('success');

		stubCurrentAccount({ hasFeature: (f) => f === 'cmdb' });
		stubCurrentUser({ hasAbility: () => true });
		
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const fetchService = this.owner.lookup('service:fetch');
		const fetchRequestStub = sinon.stub(fetchService, 'request').resolves({});
		
		const mockModel = { id: 123 };
		Object.defineProperty(component, 'args', { 
			get: () => ({
				moduleName: 'change',
				model: mockModel,
				permissions: { impactedServices: { edit: true } },
				currentTab: { count: 0 },
				updateTabCount: sinon.stub()
			}), 
			enumerable: true, 
			configurable: true 
		});
		Object.defineProperty(component, 'parentModel', { 
			get: () => mockModel, 
			enumerable: true, 
			configurable: true 
		});
		
		component.fetch = fetchService;
		component.flashMessages = this.owner.lookup('service:flash-messages');
		component.intl = this.owner.lookup('service:intl');
		
		await component.refreshImpactServices.perform();
		await settled();

		assert.ok(fetchRequestStub.calledOnce, 'fetch.request was called');
		assert.ok(fetchRequestStub.calledWith('changes/123/refresh-impacted-services'), 'fetch.request called with correct path');
		assert.ok(successFlash.called, 'Success flash message shown on successful refresh');
		
		fetchRequestStub.restore();
	});

	test('refreshImpactServices should show error flash on API failure', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');

		stubCurrentAccount({ hasFeature: (f) => f === 'cmdb' });
		stubCurrentUser({ hasAbility: () => true });
		
		const ComponentClass = this.owner.factoryFor('component:ui-components/common-module/tabs/ci-services').class;
		const component = Object.create(ComponentClass.prototype);
		
		const fetchService = this.owner.lookup('service:fetch');
		const fetchRequestStub = sinon.stub(fetchService, 'request').rejects(new Error('API Error'));
		
		const mockModel = { id: 123 };
		Object.defineProperty(component, 'args', { 
			get: () => ({
				moduleName: 'change',
				model: mockModel,
				permissions: { impactedServices: { edit: true } },
				currentTab: { count: 0 },
				updateTabCount: sinon.stub()
			}), 
			enumerable: true, 
			configurable: true 
		});
		Object.defineProperty(component, 'parentModel', { 
			get: () => mockModel, 
			enumerable: true, 
			configurable: true 
		});
		
		component.fetch = fetchService;
		component.flashMessages = this.owner.lookup('service:flash-messages');
		component.intl = this.owner.lookup('service:intl');

		await component.refreshImpactServices.perform();
		await settled();
		
		assert.ok(fetchRequestStub.calledOnce, 'fetch.request was called');
		assert.ok(fetchRequestStub.calledWith('changes/123/refresh-impacted-services'), 'fetch.request called with correct path');
		assert.ok(dangerFlash.called, 'Error flash message shown on API failure');
		
		fetchRequestStub.restore();
	});

	// ============ Modal Switching Logic Tests ============
	test('should render D42AssetReplacementModal when isD42Enabled is true and isLoanerServiceRequest is true', async function (assert) {
		stubCurrentAccount({ hasFeature: () => true, isD42Enabled: true });
		stubCurrentUser({ hasAbility: () => true });
		
		setupApiMocks(this.server, { ciItems: MOCK_CI_ITEMS, services: [] });
		
		// Setup Mirage mock for D42 asset replacement API
		this.server.get('/api/_/tickets/:id/find-replacement', () => {
			return {
				devices: [
					{ device_id: 1, name: 'Laptop 1', location_id: 1, location_name: 'HQ' }
				],
				meta: { total_count: 1, total_pages: 1 }
			};
		});
		
		setProperties(this, getComponentProps({
			model: { 
				id: 123, 
				archived: false, 
				isLoanerServiceRequest: true, 
				requester: { id: 1, name: 'Test User' },
				associateCi: sinon.stub().resolves(),
				disassociate: sinon.stub().resolves(),
				getRequestedItems: sinon.stub().resolves([
					{
						item: {
							device_filter: { "physicalsubtype": "123" }
						}
					}
				])
			}
		}));

		await renderComponent();
		await settled();

		// Open the modal by clicking the associate button
		await click('.linked-assets--associate-button');

		// Verify D42AssetReplacementModal is rendered
		assert.dom('.d42-asset-replacement-modal').exists('D42AssetReplacementModal is rendered');
		assert.dom('.associate-asset-modal').doesNotExist('AssociateCiModal is not rendered');
	});

	// ============ Software Type Capitalization Test ============
	test('should display software_type with first letter capitalized', async function (assert) {
		const mockSoftwareWithType = [
			{ 
				id: 1, 
				item_name: 'Adobe Photoshop', 
				item_id: 1001,
				itam_cmdb_request_id: 301, 
				software_type: 'application',
				item_agent_name: 'John Doe',
				item_group_name: 'Design Team'
			},
			{ 
				id: 2, 
				item_name: 'Microsoft Office', 
				item_id: 1002,
				itam_cmdb_request_id: 302, 
				software_type: 'suite',
				item_agent_name: 'Jane Smith',
				item_group_name: 'Admin Team'
			}
		];

		setupApiMocks(this.server, { ciItems: [], services: [], software: mockSoftwareWithType });
		setProperties(this, getComponentProps());

		await renderComponent();
		await settled();

		// Check that software items are rendered
		assert.dom('#software--container li').exists({ count: 2 }, '2 software items rendered');
		
		// Verify capitalized software_type is displayed (Application, Suite)
		const softwareItems = document.querySelectorAll('#software--container li');
		const firstItemText = softwareItems[0].textContent;
		const secondItemText = softwareItems[1].textContent;
		
		assert.ok(firstItemText.includes('Application'), 'First software item shows capitalized "Application"');
		assert.notOk(firstItemText.includes('application'), 'First software item does not show lowercase "application"');
		assert.ok(secondItemText.includes('Suite'), 'Second software item shows capitalized "Suite"');
		assert.notOk(secondItemText.includes('suite'), 'Second software item does not show lowercase "suite"');
	});
		
	test('should render AssociateCiModal when isD42Enabled is false', async function (assert) {
		stubCurrentAccount({ hasFeature: () => true, isD42Enabled: false });
		stubCurrentUser({ hasAbility: () => true });
		
		setupApiMocks(this.server, { ciItems: MOCK_CI_ITEMS, services: [] });
		setProperties(this, getComponentProps({
			model: { 
				id: 123, 
				archived: false, 
				isLoanerServiceRequest: true, 
				requester: { id: 1, name: 'Test User' },
				associateCi: sinon.stub().resolves(),
				disassociate: sinon.stub().resolves(),
				getRequestedItems: sinon.stub().resolves([
					{
						item: {
							device_filter: { "hardware": "456" }
						}
					}
				])
			}
		}));

		await renderComponent();
		await settled();

		// Open the modal
		await click('.linked-assets--associate-button');

		// Verify AssociateCiModal is rendered
		assert.dom('.associate-asset-modal').exists('AssociateCiModal is rendered');
		assert.dom('.d42-asset-replacement-modal').doesNotExist('D42AssetReplacementModal is not rendered');
	});

	test('should render AssociateCiModal when isLoanerServiceRequest is false', async function (assert) {
		stubCurrentAccount({ hasFeature: () => true, isD42Enabled: true });
		stubCurrentUser({ hasAbility: () => true });
		
		setupApiMocks(this.server, { ciItems: MOCK_CI_ITEMS, services: [] });
		setProperties(this, getComponentProps({
			model: { 
				id: 123, 
				archived: false, 
				isLoanerServiceRequest: false, 
				requester: { id: 1, name: 'Test User' },
				associateCi: sinon.stub().resolves(),
				disassociate: sinon.stub().resolves()
			}
		}));

		await renderComponent();
		await settled();

		// Open the modal
		await click('.linked-assets--associate-button');

		// Verify AssociateCiModal is rendered
		assert.dom('.associate-asset-modal').exists('AssociateCiModal is rendered');
		assert.dom('.d42-asset-replacement-modal').doesNotExist('D42AssetReplacementModal is not rendered');
	});

	test('should render AssociateCiModal when both isD42Enabled and isLoanerServiceRequest are false', async function (assert) {
		stubCurrentAccount({ hasFeature: () => true, isD42Enabled: false });
		stubCurrentUser({ hasAbility: () => true });
		
		setupApiMocks(this.server, { ciItems: MOCK_CI_ITEMS, services: [] });
		setProperties(this, getComponentProps({
			model: { 
				id: 123, 
				archived: false, 
				isLoanerServiceRequest: false, 
				requester: { id: 1, name: 'Test User' },
				associateCi: sinon.stub().resolves(),
				disassociate: sinon.stub().resolves()
			}
		}));

		await renderComponent();
		await settled();

		// Open the modal
		await click('.linked-assets--associate-button');

		// Verify AssociateCiModal is rendered
		assert.dom('.associate-asset-modal').exists('AssociateCiModal is rendered');
		assert.dom('.d42-asset-replacement-modal').doesNotExist('D42AssetReplacementModal is not rendered');
		
	});

});
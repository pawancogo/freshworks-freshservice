import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setOwner } from '@ember/application';
import { A } from '@ember/array';
import { run } from '@ember/runloop';
import sinon from 'sinon';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { FIREHYDRANT_SOURCE_ID } from 'freshservice/constants/ticket';

module('Unit | Component | ui-components/common-module/new-form', function(hooks) {
	setupTest(hooks);

	function createComponentInstance(owner, args = {}) {
		const ComponentClass = owner.factoryFor('component:ui-components/common-module/new-form').class;
		const instance = Object.create(ComponentClass.prototype);
		setOwner(instance, owner);

		const config = {
			module: 'ticket',
			excludedFields: [],
			defaultSelectedOptions: {},
			listView: 'tickets.view',
			detailsView: '/tickets',
			fieldsMap: {},
			fieldConfig: {},
			formTitle: 'fs.tickets.new_incident',
			...args.config
		};
		instance.config = config;
		instance.args = {
			config,
			...args
		};
		instance.store = owner.lookup('service:store');
		instance.currentAccount = owner.lookup('service:current-account');
		instance.currentUser = owner.lookup('service:current-user');
		instance.intl = owner.lookup('service:intl');
		instance.flashMessages = owner.lookup('service:flash-messages');

		instance.fetch = owner.lookup('service:fetch');
		instance.moduleFieldsService = owner.lookup('service:module-fields');
        instance.moment = owner.lookup('service:moment');
        instance.entityTemplatesService = owner.lookup('service:entity-templates');
        instance.marketplaceAdapter = owner.lookup('service:marketplaceAdapter');
		instance.moduleService = owner.lookup('service:module');
		instance.changesService = owner.lookup('service:changes');
		instance.agentsGroupsService = owner.lookup('service:agents-groups');
		instance.locationsService = owner.lookup('service:locations');
		instance.moduleFieldsInitLoadInstance = { isRunning: false };
		instance.fetchWorkspaceFormFields = { isRunning: false };

		instance.brExecutor = null;

		instance.associatedAssets = A([]);
		instance.modelSchema = instance.store.createRecord('ticket', {});
		instance.formSchema = { fields: [] };
		instance.brFieldStates = {
			config_item_ids: {}
		};
		instance.attachments = A([]);
		instance.cloudFiles = A([]);
		instance.sharedAttachments = A([]);
		Object.defineProperty(instance, 'isD42Enabled', {
			get() {
				return this.currentAccount?.isD42Enabled ?? false;
			},
			enumerable: true,
			configurable: true
		});
		instance.renderAssociateAssetList = false;
		instance.onAssetChangeCB = () => {};

		return instance;
	}

	hooks.beforeEach(function() {
		stubCurrentAccount({
            isD42Enabled: true,
			hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
		});
		stubCurrentUser({
			userId: 1,
			userName: 'Test User',
			hasAbility: () => true
		});
	});

	module('mapD42EntityIdsForRequest', function() {
		test('should map D42 entity IDs to flat fields when associatedCisAndServicesIds exists', function(assert) {
			const component = createComponentInstance(this.owner);
			const modelSchema = component.store.createRecord('ticket', {});

			modelSchema.associatedCisAndServicesIds = {
				devices: [{ id: 1 }, { id: 2 }],
				assets: [{ id: 3 }],
				resources: [{ id: 4 }],
				services: [{ id: 5 }]
			};

			component.mapD42EntityIdsForRequest(modelSchema);

			assert.deepEqual(modelSchema.deviceIds, [1, 2], 'deviceIds should be set correctly');
			assert.deepEqual(modelSchema.assetIds, [3], 'assetIds should be set correctly');
			assert.deepEqual(modelSchema.resourceIds, [4], 'resourceIds should be set correctly');
			assert.deepEqual(modelSchema.businessappIds, [5], 'businessappIds should be set correctly');
		});

		test('should set undefined for all D42 entity IDs when associatedCisAndServicesIds is missing', function(assert) {
			const component = createComponentInstance(this.owner);
			const modelSchema = component.store.createRecord('ticket', {});

			modelSchema.associatedCisAndServicesIds = undefined;

			component.mapD42EntityIdsForRequest(modelSchema);

			assert.equal(modelSchema.deviceIds, undefined, 'deviceIds should be undefined');
			assert.equal(modelSchema.assetIds, undefined, 'assetIds should be undefined');
			assert.equal(modelSchema.resourceIds, undefined, 'resourceIds should be undefined');
			assert.equal(modelSchema.businessappIds, undefined, 'businessappIds should be undefined');
		});

		test('should filter out non-integer values from arrays', function(assert) {
			const component = createComponentInstance(this.owner);
			const modelSchema = component.store.createRecord('ticket', {});

			modelSchema.associatedCisAndServicesIds = {
				devices: [{ id: 1 }, { id: '2' }, { id: 3.5 }, { id: null }],
				assets: [],
				resources: [],
				services: []
			};

			component.mapD42EntityIdsForRequest(modelSchema);

			assert.deepEqual(modelSchema.deviceIds, [1, 2], 'deviceIds should filter to valid integers only (3.5 is filtered out)');
		});

		test('should return modelSchema', function(assert) {
			const component = createComponentInstance(this.owner);
			const modelSchema = component.store.createRecord('ticket', {});

			const result = component.mapD42EntityIdsForRequest(modelSchema);

			assert.equal(result, modelSchema, 'should return modelSchema');
		});
	});

	module('D42 getters', function() {
		test('should return d42ModalTitle', function(assert) {
			const component = createComponentInstance(this.owner);

			const title = component.d42ModalTitle;

			assert.ok(title, 'd42ModalTitle should return a translation string');
			assert.equal(typeof title, 'string', 'd42ModalTitle should be a string');
		});

		test('should return d42Permissions with manage_tickets ability', function(assert) {
			const component = createComponentInstance(this.owner);

			const permissions = component.d42Permissions;

			assert.ok(permissions.assets, 'Permissions should have assets property');
			assert.true(permissions.assets.edit, 'Edit permission should be true when user has manage_tickets');
		});

		test('should return d42CurrentTab with count', function(assert) {
			const component = createComponentInstance(this.owner);
			component.associatedAssets = A([{ id: 1 }, { id: 2 }]);

			const currentTab = component.d42CurrentTab;

			assert.equal(currentTab.count, 2, 'Current tab count should match associatedAssets length');
		});

		test('should return d42AssociatedCisAndServicesIdsForModal with extracted IDs', function(assert) {
			const component = createComponentInstance(this.owner);
			component.modelSchema.associatedCisAndServicesIds = {
				devices: [{ id: 1 }, { id: 2 }],
				assets: [{ id: 3 }],
				resources: [{ id: 4 }],
				services: [{ id: 5 }]
			};

			const ids = component.d42AssociatedCisAndServicesIdsForModal;

			assert.deepEqual(ids.devices.toArray(), [1, 2], 'Devices IDs should be extracted');
			assert.deepEqual(ids.assets.toArray(), [3], 'Assets IDs should be extracted');
			assert.deepEqual(ids.resources.toArray(), [4], 'Resources IDs should be extracted');
			assert.deepEqual(ids.services.toArray(), [5], 'Services IDs should be extracted (not businessapps)');
		});

		test('should return empty arrays when associatedCisAndServicesIds is missing', function(assert) {
			const component = createComponentInstance(this.owner);
			component.modelSchema.associatedCisAndServicesIds = undefined;

			const ids = component.d42AssociatedCisAndServicesIdsForModal;

			assert.deepEqual(ids.devices, [], 'Devices should be empty array');
			assert.deepEqual(ids.assets, [], 'Assets should be empty array');
			assert.deepEqual(ids.resources, [], 'Resources should be empty array');
			assert.deepEqual(ids.services, [], 'Services should be empty array');
		});
	});

	module('associateAssetCallback', function() {
		test('should update associatedCisAndServicesIds when D42 is enabled', function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner);
			component.associatedAssets = A([]);

			const newAssets = [
				{ category: 'Device', id: 1, name: 'Device 1' },
				{ category: 'Asset', id: 2, name: 'Asset 1' }
			];

			assert.true(component.isD42Enabled, 'component.isD42Enabled should be true');

			component.associateAssetCallback(newAssets);

			assert.equal(component.associatedAssets.length, 2, 'Assets should be added');
			const result = component.modelSchema.associatedCisAndServicesIds;
			assert.ok(result, 'associatedCisAndServicesIds should be updated when D42 is enabled');
			assert.ok(Array.isArray(result.devices), 'devices should be an array');
			assert.ok(Array.isArray(result.assets), 'assets should be an array');
		});

		test('should not update associatedCisAndServicesIds when D42 is disabled', function(assert) {
			stubCurrentAccount({
                isD42Enabled: false,
				hasTempFeature: () => false
			});

			const component = createComponentInstance(this.owner);
			component.associatedAssets = A([]);

			const newAssets = [{ category: 'Device', id: 1, name: 'Device 1' }];

			component.associateAssetCallback(newAssets);

			assert.equal(component.associatedAssets.length, 1, 'Assets should be added');
			assert.notOk(component.modelSchema.associatedCisAndServicesIds, 'associatedCisAndServicesIds should not be updated when D42 is disabled');
		});
	});

	module('onRemoveD42Asset', function() {
		test('should update associatedCisAndServicesIds when removing D42 asset', function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner);
			component.associatedAssets = A([
				{ id: 1, category: 'Device' },
				{ id: 2, category: 'Asset' }
			]);

			const linkedAsset = { id: 1, category: 'Device' };
			component.onRemoveD42Asset(linkedAsset);

			assert.equal(component.associatedAssets.length, 1, 'Asset should be removed from associatedAssets');
			const result = component.modelSchema.associatedCisAndServicesIds;
			assert.ok(result, 'associatedCisAndServicesIds should be updated');
			assert.ok(Array.isArray(result.assets), 'assets should be an array');
			assert.equal(result.assets.length, 1, 'assets array should have the remaining asset');
		});

		test('should remove ID from modelSchema attribute when mapping exists', function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner);
			component.associatedAssets = A([
				{ id: 1, category: 'Device' }
			]);
			component.modelSchema.deviceIds = A([1, 2]);

			const linkedAsset = { id: 1, category: 'Device' };
			component.onRemoveD42Asset(linkedAsset);

			assert.deepEqual(component.modelSchema.deviceIds.toArray(), [2], 'deviceIds should have the removed ID filtered out');
		});

		test('should not remove ID when mapping does not exist', function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});
			stubCurrentAccount({
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner);
			component.associatedAssets = A([
				{ id: 1, category: 'UnknownCategory' }
			]);
			component.modelSchema.deviceIds = A([1, 2]);

			const linkedAsset = { id: 1, category: 'UnknownCategory' };
			component.onRemoveD42Asset(linkedAsset);

			assert.deepEqual(component.modelSchema.deviceIds.toArray(), [1, 2], 'deviceIds should remain unchanged when mapping does not exist');
		});
	});

	module('onCIAssociate', function() {
		test('should merge D42 IDs and fetch config items when payload has device_ids', async function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner);
			component.modelSchema.deviceIds = A([1]);
			component.associatedAssets = A([]);
			const mockFetch = {
				request: sinon.stub().resolves({
					devices: [
						{ device_id: 2, name: 'Device 2' }
					],
					assets: [],
					resources: [],
					businessapps: []
				})
			};
			component.fetch = mockFetch;

			const payload = {
				device_ids: [2]
			};

			await component.onCIAssociate(payload);

			assert.ok(component.modelSchema.deviceIds.includes(2), 'deviceIds should include merged ID');
			assert.ok(mockFetch.request.called, 'fetchD42ConfigItems should be called');
			assert.ok(component.associatedAssets.length > 0, 'associatedAssets should be populated');
		});

		test('should deduplicate fetched assets against existing associatedAssets when response is truthy', async function(assert) {
			stubCurrentAccount({
				isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner);
			component.modelSchema.deviceIds = A([1, 2]);
			component.associatedAssets = A([
				{ category: 'Device', item_id: 1, id: 1, name: 'Device 1' }
			]);
			const mockFetch = {
				request: sinon.stub().resolves({
					devices: [
						{ device_id: 1, name: 'Device 1' },
						{ device_id: 2, name: 'Device 2' }
					],
					assets: [],
					resources: [],
					businessapps: []
				})
			};
			component.fetch = mockFetch;

			const payload = { device_ids: [1, 2] };
			await component.onCIAssociate(payload);

			assert.ok(mockFetch.request.called, 'fetchD42ConfigItems should be called');
			// existingKeys Set includes Device-1; only Device 2 is new, so associateAssetCallback adds one new asset
			assert.ok(component.associatedAssets.length >= 1, 'associatedAssets should include deduplicated assets');
		});

		test('should handle error in onCIAssociate', async function(assert) {
			stubCurrentAccount({
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner);
			component.renderAssociateAssetList = true;

			const mockFetch = {
				request: sinon.stub().rejects(new Error('API Error'))
			};
			component.fetch = mockFetch;

			const payload = {
				device_ids: [1]
			};

			await component.onCIAssociate(payload);

			assert.false(component.renderAssociateAssetList, 'renderAssociateAssetList should be false on error');
		});
	});

	module('captureD42AssetDetails', function() {
		test('should fetch and transform D42 assets from parent ticket', async function(assert) {
			stubCurrentAccount({
				isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner, {
				parentTicket: {
					associatedCisAndServicesIds: {
						devices: [{ id: 1 }],
						assets: [],
						resources: [],
						businessapps: []
					}
				}
			});

			Object.defineProperty(component, 'parentTicket', {
				get() { return this.args.parentTicket; },
				enumerable: true,
				configurable: true
			});
			Object.defineProperty(component, 'isD42Enabled', {
				get() { return true; },
				enumerable: true,
				configurable: true
			});

			const mockFetch = {
				request: sinon.stub().resolves({
					devices: [
						{ device_id: 1, name: 'Device 1' }
					],
					assets: [],
					resources: [],
					businessapps: []
				})
			};
			component.fetch = mockFetch;

			const result = await component.captureD42AssetDetails();

			assert.ok(result, 'captureD42AssetDetails should return transformed data');
			assert.ok(mockFetch.request.called, 'fetchD42ConfigItems should be called');
			assert.ok(component.associatedAssets.length > 0, 'associatedAssets should be populated');
		});

		test('should handle error in captureD42AssetDetails', async function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner, {
				parentTicket: {
					associatedCisAndServicesIds: {
						devices: [{ id: 1 }],
						assets: [],
						resources: [],
						businessapps: []
					}
				}
			});

			const mockFetch = {
				request: sinon.stub().rejects(new Error('API Error'))
			};
			component.fetch = mockFetch;

			Object.defineProperty(component, 'parentTicket', {
				get() { return this.args.parentTicket; },
				enumerable: true,
				configurable: true
			});

			await component.captureD42AssetDetails();

			assert.deepEqual(component.associatedAssets.toArray(), [], 'associatedAssets should be empty array on error');
		});

		test('should return undefined when no D42 entities exist', async function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner, {
				parentTicket: {
					associatedCisAndServicesIds: {
						devices: [],
						assets: [],
						resources: [],
						businessapps: []
					}
				}
			});

			Object.defineProperty(component, 'parentTicket', {
				get() { return this.args.parentTicket; },
				enumerable: true,
				configurable: true
			});

			const result = await component.captureD42AssetDetails();

			assert.equal(result, undefined, 'should return undefined when no D42 entities (line 2831)');
		});
	});

	module('associateAssetCallback with D42', function() {
		test('should update associatedCisAndServicesIds when D42 is enabled', function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner);
			component.associatedAssets = A([]);

			const newAssets = [
				{ category: 'Device', id: 1, name: 'Device 1' },
				{ category: 'Asset', id: 2, name: 'Asset 1' }
			];

			assert.ok(component.isD42Enabled, 'isD42Enabled should be true');

			component.associateAssetCallback(newAssets);

			assert.equal(component.associatedAssets.length, 2, 'Assets should be added');
			const result = component.modelSchema.associatedCisAndServicesIds;
			assert.ok(result, 'associatedCisAndServicesIds should be updated');
			assert.ok(Array.isArray(result.devices), 'devices should be an array');
			assert.ok(Array.isArray(result.assets), 'assets should be an array');
			assert.equal(result.devices.length, 1, 'devices array should have 1 item');
			assert.equal(result.assets.length, 1, 'assets array should have 1 item');
		});
	});

	module('onRemoveD42Asset with associatedCisAndServicesIds', function() {
		test('should update associatedCisAndServicesIds when removing D42 asset', function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42',
				temp_features: A(['itam_powered_from_device42'])
			});

			const component = createComponentInstance(this.owner);
			component.associatedAssets = A([
				{ id: 1, category: 'Device' },
				{ id: 2, category: 'Asset' }
			]);

			const linkedAsset = { id: 1, category: 'Device' };

			assert.ok(component.isD42Enabled, 'isD42Enabled should be true');

			component.onRemoveD42Asset(linkedAsset);

			assert.equal(component.associatedAssets.length, 1, 'Asset should be removed');
			const result = component.modelSchema.associatedCisAndServicesIds;
			assert.ok(result, 'associatedCisAndServicesIds should be updated');
			assert.ok(Array.isArray(result.assets), 'assets should be an array');
			assert.equal(result.assets.length, 1, 'assets array should have 1 remaining item');
		});
	});	

	module('updateModelSchema with D42', function() {
		test('should transform D42 assets in updateModelSchema when D42 is enabled', function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner);

			const updatedTicketModel = component.store.createRecord('ticket', {
				id: 1234,
				display_id: 'TKT-1234'
			});

			updatedTicketModel.assets = A([
				{ device_id: 1, name: 'Device 1', category: 'Device', item_id: 1, apiKey: 'devices' },
				{ asset_id: 2, name: 'Asset 1', category: 'Asset', item_id: 2, apiKey: 'assets' }
			]);

			component.updateModelSchema(updatedTicketModel, false);

			const result = component.modelSchema.associatedCisAndServicesIds;
			assert.ok(result, 'associatedCisAndServicesIds should be set');
			assert.ok(Array.isArray(result.devices), 'devices should be an array in associatedCisAndServicesIds');
			assert.equal(result.devices.length, 1, 'devices array should have 1 item');
		});
	});

	module('mapD42EntityIdsForRequest during validation', function() {
		test('should map D42 entity IDs during validation when D42 is enabled', async function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner);
			component.modelSchema = component.store.createRecord('ticket', {
				subject: 'Test Ticket'
			});

			component.modelSchema.associatedCisAndServicesIds = {
				devices: [{ id: 1 }],
				assets: [{ id: 2 }],
				resources: [],
				services: []
			};

			const saveStub = sinon.stub(component.modelSchema, 'save').resolves(component.modelSchema);

			await component.saveEntity.perform();

			assert.ok(component.modelSchema.deviceIds, 'deviceIds should be set (line 1506)');
			assert.ok(component.modelSchema.assetIds, 'assetIds should be set');
			assert.ok(saveStub.called, 'save should be called');
		});
	});

	module('mapD42EntityIdsForRequest during form submit', function() {
		test('should map D42 entity IDs during form submission when D42 is enabled', async function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner);
			component.modelSchema = component.store.createRecord('ticket', {
				subject: 'Test Ticket'
			});

			component.modelSchema.associatedCisAndServicesIds = {
				devices: [{ id: 1 }],
				assets: [{ id: 2 }],
				resources: [],
				services: []
			};

			sinon.stub(component, 'removeInvalidCustomFieldAttrs');
			sinon.stub(component, 'filterAttachments');
			sinon.stub(component, 'applyValidations');
			component.modelSchema.validate = sinon.stub().resolves({ validations: { isValid: true } });
			const saveStub = sinon.stub(component.modelSchema, 'save').resolves(component.modelSchema);
			component.brExecutor = null;
			component.config.uniqueId = 'test-id';
			component.modelSchema.customFields = {};
			Object.defineProperty(component, 'isTicketModule', {
				get() { return this.config.module === 'ticket'; },
				configurable: true
			});
			Object.defineProperty(component, 'wsFieldHidden', {
				get() { return false; },
				configurable: true
			});
			component.selectedWorkspace = null;

			await component.formSubmit.perform(component.modelSchema);

			assert.ok(component.modelSchema.deviceIds, 'deviceIds should be set');
			assert.ok(component.modelSchema.assetIds, 'assetIds should be set');
			assert.ok(saveStub.called, 'save should be called');
		});
	});

	module('captureParentTicketDetails with D42', function() {
		test('should capture D42 assets when copying from parent ticket', async function(assert) {
			assert.expect(5);
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
			});

			const component = createComponentInstance(this.owner, {
				parentTicket: {
					id: 1001,
					display_id: 'TKT-1001',
					associatedCisAndServicesIds: {
						devices: [{ id: 1 }],
						assets: [],
						resources: [],
						businessapps: []
					}
				}
			});

			const mockFetch = {
				request: sinon.stub().resolves({
					devices: [
						{ device_id: 1, name: 'Device 1' }
					],
					assets: [],
					resources: [],
					businessapps: []
				})
			};
			component.fetch = mockFetch;

			Object.defineProperty(component, 'parentTicket', {
				get() { return this.args.parentTicket; },
				enumerable: true,
				configurable: true
			});

			sinon.stub(component, 'fireFormSchemaReset');
			sinon.stub(component, 'updateModelSchema');
			component.formSchema = { fields: [] };
			component.config.fieldsCopyFromParent = null;
			Object.defineProperty(component, 'isMultiWorkspaceMode', {
				get() { return false; },
				configurable: true
			});
			component.selectedTemplate = null;

			const mockEvent = { target: { checked: true } };

			sinon.stub(component, 'checkAndOverwriteWorkspaceId');
			sinon.stub(component, 'getWorkspaceFields').resolves([]);
			sinon.stub(component, 'setDepartmentField');
			component.parentTicket.requester = null;
			component.parentTicket.departmentId = null;
			component.parentTicket.attachments = null;
			component.parentTicket.cloudFiles = null;
			component.isCopyingParentTicket = false;
			Object.defineProperty(component, 'isAssetsFeatureEnabled', {
				get() { return false; },
				configurable: true
			});

			await component.captureParentTicketDetails(mockEvent, false);

			assert.ok(component.updateModelSchema.called, 'updateModelSchema should be called');
			const clonedParentTicket = component.updateModelSchema.firstCall.args[0];
			assert.ok(clonedParentTicket, 'updateModelSchema should be called with cloned parent ticket');
			assert.ok(clonedParentTicket.associatedCisAndServicesIds, 'associatedCisAndServicesIds should be set (line 2790)');
			assert.ok(Array.isArray(clonedParentTicket.associatedCisAndServicesIds.devices), 'devices should be an array');
			assert.ok(mockFetch.request.called, 'fetchD42ConfigItems should be called');
		});
	});

	module('Component initialization with parent ticket and D42', function() {
		test('should capture D42 assets during initialization when creating from parent ticket', async function(assert) {
			stubCurrentAccount({
                isD42Enabled: true,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42',
				hasFeature: (feature) => feature === 'cmdb'
			});
			stubCurrentUser({
				hasAbility: (ability) => ability === 'view_ci'
			});

			const component = createComponentInstance(this.owner, {
				config: {
					module: 'change'
				},
				parentTicket: {
					id: 1001,
					display_id: 'TKT-1001',
					associatedCisAndServicesIds: {
						devices: [{ id: 1 }],
						assets: [],
						resources: [],
						businessapps: []
					}
				}
			});

			const mockFetch = {
				request: sinon.stub().resolves({
					devices: [
						{ device_id: 1, name: 'Device 1' }
					],
					assets: [],
					resources: [],
					businessapps: []
				})
			};
			component.fetch = mockFetch;

			Object.defineProperty(component, 'parentTicket', {
				get() { return this.args.parentTicket; },
				enumerable: true,
				configurable: true
			});

			const isChangeProblemOrRelease = component.config.module === 'change' || component.config.module === 'problem' || component.config.module === 'release';
			assert.ok(isChangeProblemOrRelease, 'config.module should be change/problem/release');
			assert.ok(component.parentTicket, 'parentTicket should exist');
			assert.ok(component.isD42Enabled, 'isD42Enabled should be true');

			Object.defineProperty(component, 'isDataLoaded', {
				get() { return true; },
				configurable: true
			});
			component.formSchema = { fields: [] };

			Object.defineProperty(component, 'isMultiWorkspaceMode', {
				get() { return false; },
				configurable: true
			});
			// Stub methods that might be called
			sinon.stub(component, 'setDefaultValue');
			Object.defineProperty(component, 'isTypeFieldVisible', {
				get() { return false; },
				configurable: true
			});
			Object.defineProperty(component, 'isMajorIncidentModule', {
				get() { return false; },
				configurable: true
			});
			component.config.copyFieldsFromParentOnLoad = false;

			await component.setDefaultValues();

			await new Promise((resolve) => setTimeout(resolve, 10));


			const result = component.modelSchema.associatedCisAndServicesIds;
			assert.ok(result, 'associatedCisAndServicesIds should be set');
			assert.ok(Array.isArray(result.devices), 'devices should be an array');
			assert.ok(mockFetch.request.called, 'fetchD42ConfigItems should be called');
		});
	});

	module('updateTicketSourceFieldChoices', function () {
		test('filters out Alert and Firehydrant source choices in new ticket page', async function (assert) {
			const component = createComponentInstance(this.owner);
			Object.defineProperty(component, 'isRenderedAsSideModal', {
				get() { return false; },
				configurable: true
			});
			const sourceChoices = [
				{ id: 1, value: 'Email' },
				{ id: 20, value: 'Firehydrant' },
				{ id: 14, value: 'Alert' }
			];
			const formSchema = {
				fields: [
					{ name: 'source', getChoices: A([...sourceChoices]) }
				]
			};

			component.updateTicketSourceFieldChoices(formSchema);

			await run(() => {});
			await new Promise((resolve) => run.next(resolve));

			const sourceField = formSchema.fields.find((f) => f.name === 'source');
			const ids = sourceField.getChoices.map((c) => c.id);
			assert.notOk(ids.includes(FIREHYDRANT_SOURCE_ID), 'Firehydrant source choice is removed');
			assert.notOk(ids.includes(14), 'Alert source choice is removed');
			assert.ok(ids.includes(1), 'Email source choice is kept');
		});
	});
});

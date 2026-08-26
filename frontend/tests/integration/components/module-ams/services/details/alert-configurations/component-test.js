import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, find, settled } from '@ember/test-helpers';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import Response from "ember-cli-mirage/response";
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import alertConfigurationsTab from 'freshservice/tests/pages/components/module-ams/services/details/alert-configurations';
import { serviceAssociationModal, serviceAssociationConfirmModal } from 'freshservice/tests/pages/components/module-ams/services/map-existing-mtool';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const TEST_USER = {
	privileges: ['manage_ci', 'view_alerts', 'manage_alerts', 'configure_alert_management'],
	preferences: { shortcuts_enabled: false },
	scoped_privileges: { 0: ['manage_ci', 'manage_alerts'], 1: [], 2: [], 3: [] }
};

const TEST_ACCOUNT = {
	features: ['service_awareness', 'alert_management']
};

const MULTI_WS_ACCOUNT = {
	...TEST_ACCOUNT,
	temp_features: [],
	hasWorkspaceFeature: () => true,
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

async function setupModel(data = {}, traits = []) {
	// create a record
	const attributes = {
		id: 1,
		display_id: 1,
		workspace_id: 8,
		user_id: 1,
		asset_ref_id: 11,
		asset_type_id: 11,
		...data
	};
	this.server.create('service', attributes, 'withTypeFields', ...traits);

	const record = await this.store.findRecord('service', attributes.id);

	this.setProperties({ model: record });
}

const setUpUsersForMultiWorkspace = (user = {}, account = {}) => {
	stubCurrentUser({
		...TEST_USER,
		userData: {
			privileged_workspaces: {
				manage_ci: [8, 11, 9, 12, 23]
			}
		},
		...user
	});
	stubCurrentAccount({ ...MULTI_WS_ACCOUNT, currentWorkspaceId: 8, ...account });
};

async function renderComponent() {
	await render(hbs`<ModuleAms::Services::Details::AlertConfigurations @model={{this.model}} />`);
}

function createIntegrationList(assetId = null) {
	this.server.create('integration', {
		name: 'Isolated',
		settings: { auth_type: 'header' },
		workspace_id: 8
	});
	this.server.createList('integration', 40, {
		name: 'Integration',
		settings: { auth_type: 'header' },
		workspace_id: 8,
		...assetId ? { asset_mapping_settings: { asset_id: +assetId, type: 1 } } : {},
	});

}

async function openServiceAssociationModal(triggerDropdown = true) {
	if (triggerDropdown) {
		await alertConfigurationsTab.addMToolBtn.click();
		await alertConfigurationsTab.mToolOptions.objectAt(0).click();
	} else {
		await alertConfigurationsTab.addIntegration.click();
	}
}

const clearStorages = () => {
	window.localStorage?.clear();
	window.sessionStorage?.clear();
	resetStorages();
};

module('Integration | Component | module-ams/services/details/alert-configurations', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.server.loadFixtures('services');
		this.server.loadFixtures('sources');
		this.store = this.owner.lookup('service:store');
		this.integrationService = this.owner.lookup('service:alert-integration');
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		this.server.loadFixtures('workspaces', 'asset-types', 'asset-type-fields');

		await setupModel.call(this);
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:services');

		clearStorages();
	});

	test('it should render the Service Detail (Alert Configurations) tab', async function (assert) {
		createIntegrationList.call(this, this.model.id);
		await renderComponent();

		assert.ok(alertConfigurationsTab.isVisible, 'It should render the Alert Configurations tab');
		assert.equal(alertConfigurationsTab.items.length, 30, 'Should render 30 alerts in a page');

		await alertConfigurationsTab.pagination.next.click();
		assert.equal(alertConfigurationsTab.items.length, 10, 'Should render 10 alerts in a page');
	});

	test('it should render the Service Detail (Alert Configurations) tab with temp flag', async function (assert) {
		createIntegrationList.call(this, this.model.id);
		setUpUsersForMultiWorkspace({}, { temp_features: ['shm_post_ga_enhancement_p2'] });
		await renderComponent();

		assert.ok(alertConfigurationsTab.isVisible, 'It should render the Alert Configurations tab');
		assert.equal(alertConfigurationsTab.items.length, 30, 'Should render 30 alerts in a page');
		await alertConfigurationsTab.pagination.page.objectAt(1).click();
		assert.equal(alertConfigurationsTab.items.length, 10, 'Should render 10 alerts in a page');
	});

	test('it should render service association modal', async function (assert) {
		createIntegrationList.call(this, this.model.id);
		setUpUsersForMultiWorkspace();
		await renderComponent();
		await openServiceAssociationModal(true);

		assert.ok(serviceAssociationModal.isVisible, 'It should open the service association modal');
		await serviceAssociationModal.mapAssociation.objectAt(0).click();
		await serviceAssociationModal.footer.confirm.click();
		await settled();
		assert.ok(serviceAssociationConfirmModal.isVisible, 'It should close the service association confirm modal');
	});

	test('it should render service association modal with integrations assigned to other services', async function (assert) {
		createIntegrationList.call(this, 15);
		setUpUsersForMultiWorkspace();
		await renderComponent();
		await openServiceAssociationModal(false);
		assert.ok(serviceAssociationConfirmModal.isVisible, 'It should open the service association confirm modal');

		await serviceAssociationModal.mapAssociation.objectAt(1).click();
		await serviceAssociationModal.footer.confirm.click();
		assert.ok(serviceAssociationConfirmModal.isVisible, 'It should open the service association confirm modal');

		await serviceAssociationConfirmModal.footer.confirm.click();
		assert.notOk(serviceAssociationModal.isVisible, 'It should close the service association modal');
	});

	test('it should not close the service association modal when no integrations are selected', async function (assert) {
		createIntegrationList.call(this, this.model.id);
		setUpUsersForMultiWorkspace();
		await renderComponent();
		await openServiceAssociationModal(true);

		const confirmButton = find(serviceAssociationModal.footer.confirm.scope);
		confirmButton.classList.remove('disabled');

		await serviceAssociationModal.footer.confirm.click();

		assert.notOk(serviceAssociationModal.isVisible, 'It should close the service association modal');
	});

	test('it should render service association modal without confirmation (asset_id: null)', async function (assert) {
		createIntegrationList.call(this);
		setUpUsersForMultiWorkspace();
		await renderComponent();

		await openServiceAssociationModal(false);
		await serviceAssociationModal.mapAssociation.objectAt(4).click();
		// TODO: To check the length of the integrations
		await serviceAssociationModal.footer.confirm.click();
		assert.notOk(serviceAssociationModal.isVisible, 'It should close the service association modal');
	});

	test('it should render fail saving service integration association', async function (assert) {
		this.server.put('/api/_/ams/services/integrations/:id', () => {
			return new Response(500, {}, {});
		});
		createIntegrationList.call(this);
		setUpUsersForMultiWorkspace();
		await renderComponent();

		await openServiceAssociationModal(false);
		await serviceAssociationModal.mapAssociation.objectAt(4).click();
		await serviceAssociationModal.footer.confirm.click();
		assert.notOk(serviceAssociationModal.isVisible, 'It should close the service association modal');
	});

	test('it should open and close service alert association notification', async function (assert) {
		setUpUsersForMultiWorkspace({}, { temp_features: [] });
		await renderComponent();
		await openServiceAssociationModal(false);

		assert.ok(serviceAssociationModal.serviceAlert.isVisible, 'Service alert should be visible');
		await serviceAssociationModal.serviceAlert.close.click();
		assert.notOk(serviceAssociationModal.serviceAlert.isVisible, 'Service alert should be closed');
	});

});

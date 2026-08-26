import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import overviewTab from 'freshservice/tests/pages/components/module-ams/services/details/overview';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const TEST_USER = {
	privileges: ['manage_ci', 'view_alerts', 'manage_alerts', 'configure_alert_management'],
	preferences: { shortcuts_enabled: false },
	scoped_privileges: { 0: ['manage_ci'], 1: [], 2: [], 3: [] }
};

const TEST_ACCOUNT = {
	features: ['service_awareness', 'alert_management']
};

const MULTI_WS_ACCOUNT = {
	...TEST_ACCOUNT,
	temp_features: ['shm_post_ga_enhancement_p2'],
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

	if ('has_integrations' in data) {
		record.hasIntegrations = data.has_integrations;
	}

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
	await render(hbs`
		<ModuleAms::Services::Details::Overview @model={{this.model}}/>
		<button class="tabs__item alert-configurations"></button>
	`);
}

module('Integration | Component | module-ams/services/details/overview', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		this.server.loadFixtures('workspaces', 'asset-types', 'asset-type-fields', 'integrations', 'changes');
		this.store = this.owner.lookup('service:store');

		this.sinon = getSinonContext();
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:services');
	});

	test('it should render the Service Detail (Overview) atmost 5 items', async function (assert) {
		await setupModel.call(this, { description: 'Service Detail Overview Description' });
		this.server.createList('ticket', 10, { assoc_asset_id: this.model.id, status: 2 });
		this.server.createList('alert', 10, { assets: [{ id: this.model.id }] });

		await renderComponent();

		assert.equal(overviewTab.overviewContent.description, 'Service Detail Overview Description', 'Service description displayed');
		assert.equal(overviewTab.associatedAlerts.length, 5, 'It should render atmost 5 associated alerts');
		assert.equal(overviewTab.associatedIncidents.length, 5, 'It should render atmost 5 associated incidents');
	});

	test('it should remove attachment', async function (assert) {
		const attachments = this.server.createList('attachment', 1, { id: 1, name: 'File 1', parent_id: 11, active: true });
		await setupModel.call(this, { attachments });

		await renderComponent();

		assert.equal(overviewTab.attachmentList.length, 1, 'It should have 1 attachment');
		await overviewTab.deleteAttachment.click();
		assert.equal(overviewTab.attachmentList.length, 0, 'It should have 0 attachment');
	});

	test('it should remove cloud attachment', async function (assert) {
		this.server.loadFixtures('cloud-files');
		const cloudFiles = this.server.schema.cloudFiles.all();
		await setupModel.call(this, { cloudFiles });
		const mockRequest = this.sinon.fake();
		this.server.delete('/api/_/cloud_files/:id', mockRequest);

		await renderComponent();

		assert.equal(overviewTab.attachmentList.length, 1, 'It should have 1 attachment');
		await overviewTab.deleteAttachment.click();
		assert.ok(mockRequest.calledOnce, 'It should have called delete cloud files url');
	});

	test('it should show sources banner when temp flag enabled', async function (assert) {
		setUpUsersForMultiWorkspace();
		this.servicesService = this.owner.lookup('service:services');
		await setupModel.call(this, { has_integrations: true });

		this.server.schema.integrations.all().destroy();

		await renderComponent();

		await overviewTab.alertBanner.addIntegrations.click();

		assert.ok(overviewTab.alertBanner.isVisible, 'It should render alert banner');
	});

	test('it should show sources banner without temp flag', async function (assert) {
		setUpUsersForMultiWorkspace({}, { temp_features: [] });
		this.servicesService = this.owner.lookup('service:services');
		await setupModel.call(this, { has_integrations: true });

		this.server.schema.integrations.all().destroy();

		await renderComponent();

		await overviewTab.alertBanner.addIntegrations.click();

		assert.ok(overviewTab.alertBanner.isVisible, 'It should render alert banner');
	});
});

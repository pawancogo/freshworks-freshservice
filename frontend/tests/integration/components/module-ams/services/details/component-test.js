import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { selectChoose } from 'ember-power-select/test-support';
import serviceDetailPage, { serviceDetailsHeader } from 'freshservice/tests/pages/components/module-ams/services/details';
import overviewTab from 'freshservice/tests/pages/components/module-ams/services/details/overview';
import associationsTab from 'freshservice/tests/pages/components/module-ams/services/details/associations';
import workspace from 'freshservice/utils/workspace';
import { serviceCreateForm, serviceCreateFooter } from 'freshservice/tests/pages/components/module-ams/services/create/form';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const TEST_USER = {
	privileges: ['manage_ci', 'view_alerts', 'manage_alerts', 'configure_alert_management', 'override_shifts'],
	preferences: { shortcuts_enabled: false },
	scoped_privileges: { 0: ['manage_ci', 'delete_ci'], 1: [], 2: [], 3: [] }
};

const TEST_ACCOUNT = {
	features: ['service_awareness', 'alert_management']
};

const MULTI_WS_ACCOUNT = {
	...TEST_ACCOUNT,
	features: ['service_awareness', 'alert_management', 'oncall_scheduling'],
	hasWorkspaceFeature: () => false,
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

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
	stubCurrentAccount({ ...MULTI_WS_ACCOUNT, ...account });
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

async function renderComponent() {
	await render(hbs`<ModuleAms::Services::Details @model={{this.model}}/>`);
}

module('Integration | Component | module-ams/services/details', function (hooks) {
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
		this.router = this.owner.lookup('service:router');

		this.sinon = getSinonContext();
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:services');
	});

	test('it renders the Service Detail page', async function (assert) {
		setUpUsersForMultiWorkspace();
		await setupModel.call(this, {
			name: 'My Service',
			health_status: 'needs_attention',
			impact: 'low',
			description: 'Testing if service renders',
			groupId: 5,
			type_fields: {
				health_11: 'needs_attention'
			}
		});
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');
		this.server.create('schedule', { id: 8 }, 'withShifts');
		await renderComponent();

		assert.equal(serviceDetailsHeader.title.text, 'My Service', 'Service name displayed');
		assert.equal(serviceDetailsHeader.status.text, this.intl.t('fs.services.status.needs_attention'), 'Service status displayed');
		assert.equal(serviceDetailPage.sidebar.options.objectAt(0).text, this.intl.t('fs.common.low'), 'Impact is rendered in sidebar');
		assert.ok(serviceDetailsHeader.buttons.edit.isVisible, 'Edit button is visible');
		assert.equal(serviceDetailPage.sidebar.agents.length, 3, 'Agents are rendered in sidebar');
	});

	test('it should restore service', async function (assert) {
		await setupModel.call(this, { deleted: true });
		this.sinon.stub(this.router, 'transitionTo');

		await renderComponent();
		await serviceDetailsHeader.restore.click();
		await settled();

		assert.ok(this.router.transitionTo.calledWith('services.view.index'), 'Transition to services view');
	});

	test('it should edit service', async function (assert) {
		const expectedStatus = this.intl.t('fs.services.status.operational')
		this.server.avoidUsingFixturesInAssetTypeFields = true;
		await setupModel.call(this, {
			type_fields: {
				health_11: 'need_attention',
				count_11: 1
			},
			health_status: 'needs_attention',
		});
		await renderComponent();

		await serviceDetailsHeader.buttons.edit.click();

		await selectChoose(serviceCreateForm.health.scope, 'Operational');
		await serviceCreateFooter.save.click();
		await settled();

		assert.equal(serviceDetailsHeader.status.text, expectedStatus, 'Service updated');
	});

	test('it should switch tabs', async function (assert) {
		await setupModel.call(this);
		await renderComponent();

		await serviceDetailsHeader.tabs.overview.click();
		await settled();
		assert.ok(overviewTab.isVisible, 'Overview tab is active');

		document.documentElement.scrollTop = 20;

		await serviceDetailsHeader.tabs.associations.click();
		await settled();
		assert.ok(associationsTab.isVisible, 'Associations tab is active');

		assert.equal(document.documentElement.scrollTop, 0, 'Scroll position is reset');
	});
});

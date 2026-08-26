import { module, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import relationshipTab from 'freshservice/tests/pages/components/module-ams/services/details/relationships';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { getRelationships } from 'freshservice/mirage/endpoints/services'

const TEST_USER = {
	privileges: ['manage_ci', 'view_alerts', 'manage_alerts', 'configure_alert_management'],
	preferences: { shortcuts_enabled: false },
	scoped_privileges: { 0: ['manage_ci'], 1: [], 2: [], 3: [] }
};

const TEST_ACCOUNT = {
	features: ['service_awareness', 'alert_management']
};

const TIMEOUT = 1000;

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
	await render(hbs`<ModuleAms::Services::Details::Relationships @model={{this.model}}/>`);
}

/**
 * TODO: This test is skipped because it is failing. It should be fixed.
 */
module('Integration | Component | module-ams/services/details/relationships', function (hooks) {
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
		await setupModel.call(this);
		this.sinon = getSinonContext();

		this.server.create('relationship-map', { nodeCount: 3, childCount: 3 });

		this.server.get('/api/_/assets/:id/relationships', getRelationships);
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:services');
	});

	skip('it should render map from services call', async function (assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['shm_enhancements_phase_2'] });

		this.server.get('/api/_/services/:id/tickets', () => new Response(200, {}, { tickets: [] }));
		await renderComponent();
		await waitFor(relationshipTab.flow.scope);

		assert.ok(relationshipTab.flow.isVisible, 'It should render the Relationships tab');
	});

	skip('it should render the node', async function (assert) {
		await renderComponent();

		await waitUntil(() => relationshipTab.flow.pan.node.length > 0, { timeout: TIMEOUT });

		assert.equal(relationshipTab.flow.pan.node.length, 3, 'Should have 3 nodes');
		assert.equal(relationshipTab.flow.pan.edge.length, 2, 'Should have 2 edges');
	});

	skip('it should pan the map', async function (assert) {
		await renderComponent();
		await waitFor(relationshipTab.flow.scope);

		await waitUntil(() => this.element.querySelector(relationshipTab.flow.pan.scope).getAttribute('transform'), { timeout: TIMEOUT });
		const panContainer = this.element.querySelector(relationshipTab.flow.pan.scope);
		assert.ok(panContainer.getAttribute('transform').includes('scale(1)'), 'Should have the default scale');

		await relationshipTab.actions.zoomIn.click();
		await waitUntil(() => panContainer.getAttribute('transform').includes('scale(2)'), { timeout: TIMEOUT });
		await relationshipTab.actions.zoomIn.click();
		await waitUntil(() => panContainer.getAttribute('transform').includes('scale(4)'), { timeout: TIMEOUT });
		assert.ok(panContainer.getAttribute('transform').includes('scale(4)'));

		await relationshipTab.actions.zoomOut.click();
		await waitUntil(() => panContainer.getAttribute('transform').includes('scale(2)'), { timeout: TIMEOUT });
		assert.ok(panContainer.getAttribute('transform').includes('scale(2)'), 'Should have the scale 2');

		await relationshipTab.actions.reset.click();
		await waitUntil(() => panContainer.getAttribute('transform').includes('scale(1)'), { timeout: TIMEOUT });
		assert.ok(panContainer.getAttribute('transform').includes('scale(1)'), 'Should have the default scale');
	});
});

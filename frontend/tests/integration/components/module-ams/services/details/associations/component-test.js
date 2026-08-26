import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import associationsTab from 'freshservice/tests/pages/components/module-ams/services/details/associations';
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
	await render(hbs`<ModuleAms::Services::Details::Associations @model={{this.model}}/>`);
}

module('Integration | Component | module-ams/services/details/associations', function (hooks) {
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
		this.server.createList('ticket', 40, { assoc_asset_id: this.model.id, status: 2 });
		this.server.createList('alert', 40, { assets: [{ id: this.model.id }] });
		this.sinon = getSinonContext();
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:services');
	});

	test('it should render the Service Detail (Associations) tab', async function (assert) {
		await renderComponent();

		assert.ok(associationsTab.isVisible, 'It should render the Associations tab');

		await associationsTab.tab.objectAt(0).click();
		assert.ok(associationsTab.content.alerts.isVisible, 'It should render the Alerts tab');
		
		await associationsTab.tab.objectAt(1).click();
		assert.ok(associationsTab.content.incidents.isVisible, 'It should render the Incidents tab');
		
		await associationsTab.tab.objectAt(2).click();
		assert.ok(associationsTab.content.changes.isVisible, 'It should render the Changes tab');
	});

});

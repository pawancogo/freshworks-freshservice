import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { capitalize } from '@ember/string';
import { setupMirage } from 'ember-cli-mirage/test-support';
import alertAssociations from 'freshservice/tests/pages/components/module-ams/services/details/associations/alerts';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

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
	await render(hbs`<ModuleAms::Services::Details::Associations::Alerts @model={{this.model}} @emptyViewAll={{true}} />`);
}

module('Integration | Component | module-ams/services/details/associations/alerts', function (hooks) {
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

		this.server.createList('alert', 40, { assets: [{ id: this.model.id }] });
		this.sinon = getSinonContext();
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:services');
	});

	test('it should render the Service Detail Associations - Alerts tab', async function (assert) {
		await renderComponent();

		const alert = this.server.schema.alerts.all().models.sort((a, b) => new Date(b.updatedAt) - new Date(a.updatedAt))[0];

		assert.equal(alertAssociations.items.objectAt(0).details.objectAt(0).name.text, alert.subject, 'Should render name');
		assert.equal(alertAssociations.items.objectAt(0).properties.objectAt(0).state.text, capitalize(alert.state), 'Should render status');
		assert.equal(alertAssociations.items.objectAt(0).properties.objectAt(0).severity.text, capitalize(alert.severity), 'Should render severity');
		assert.equal(alertAssociations.items.length, 30, 'Should render 30 alerts in a page');
		await alertAssociations.pagination.next.click();
		assert.equal(alertAssociations.items.length, 10, 'Should render 10 alerts in a page');
	});

	test('it should render the Service Detail Associations - Alerts tab with ViewERM enabled', async function (assert) {
		await renderComponent();

		const viewAllLink = this.element.querySelector(alertAssociations.viewAll.scope);
		assert.ok(viewAllLink.href.includes('/a/alerts/view/all_alerts'), 'View link matches when ams alert list views temp flag enabled');
	});

	test('it should fail rendering alerts', async function (assert) {
		this.server.fail = true;
		const failureFlashSpy = spyFlashMessage('danger');
    const expectedMsg = this.intl.t('fs.errors.something_went_wrong');

		await renderComponent();

		assert.ok(await failureFlashSpy.calledWith(expectedMsg), 'Error message displayed');
	});

});

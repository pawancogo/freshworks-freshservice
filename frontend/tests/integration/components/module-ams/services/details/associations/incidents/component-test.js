import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import Response from "ember-cli-mirage/response";
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import incidentAssociation from 'freshservice/tests/pages/components/module-ams/services/details/associations/incidents';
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
	await render(hbs`<ModuleAms::Services::Details::Associations::Incidents @model={{this.model}} @showPagination={{true}} />`);
}

module('Integration | Component | module-ams/services/details/associations/incidents', function (hooks) {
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
		this.sinon = getSinonContext();
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:services');
	});

	test('it should render the Service Detail Associations - Incidents tab', async function (assert) {
		await renderComponent();

		const ticket = this.server.schema.tickets.all().models.sort((a, b) => new Date(b.updatedAt) - new Date(a.updatedAt))[0];

		assert.equal(incidentAssociation.items.objectAt(0).details.objectAt(0).name.text.trim(), ticket.subject, 'Should render name');
		assert.equal(incidentAssociation.items.objectAt(0).properties.objectAt(0).priority.text.trim(), ticket.priorityName, 'Should render status');
		assert.equal(incidentAssociation.items.objectAt(0).properties.objectAt(0).status.text.trim(), ticket.statusName, 'Should render severity');
		assert.equal(incidentAssociation.items.length, 30, 'Should render 30 incidents in a page');
		await incidentAssociation.pagination.page.objectAt(1).click();
		assert.equal(incidentAssociation.items.length, 10, 'Should render 10 incidents in a page');
	});

	test('it should fail loading Changes', async function (assert) {
		this.server.get('/api/_/services/:id/tickets', () => new Response(400, {}, {}));
		this.server.get('/api/_/ticket_form_fields', () => new Response(400, {}, {}));
		const failureFlashSpy = spyFlashMessage('danger');
    const expectedMsg = this.intl.t('fs.errors.something_went_wrong');
		await renderComponent();

		assert.ok(await failureFlashSpy.calledWith(expectedMsg), 'Error messge displayed');
	});

});

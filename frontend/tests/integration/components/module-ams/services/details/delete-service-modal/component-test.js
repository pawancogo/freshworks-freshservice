import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { A } from "@ember/array";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { serviceDetailsHeader } from 'freshservice/tests/pages/components/module-ams/services/details';
import { deleteConfirmationModal, serviceDeleteModal } from 'freshservice/tests/pages/components/module-ams/services/details/delete-service-modal';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

const TEST_USER = {
	privileges: ['manage_ci', 'view_alerts', 'manage_alerts', 'configure_alert_management'],
	preferences: { shortcuts_enabled: false },
	scoped_privileges: { 0: ['manage_ci', 'delete_ci'], 1: [], 2: [], 3: [] }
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
	await render(hbs`<ModuleAms::Services::Details @model={{this.model}}/>`);
}

module('Integration | Component | module-ams/services/details/delete-service-modal', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		this.server.loadFixtures('workspaces', 'asset-types', 'asset-type-fields', 'integrations', 'changes');
		this.store = this.owner.lookup('service:store');
		this.router = this.owner.lookup('service:router');

		this.sinon = getSinonContext();
	});

	test('it should delete the service', async function (assert) {
		await setupModel.call(this);
		const successFlashSpy = spyFlashMessage('success');
    const expectedMsg = this.intl.t('fs.services.status_texts.delete_success');

		await renderComponent();

		await serviceDetailsHeader.kebabMenu.click();
		await serviceDetailsHeader.delete.click();
		await settled();

		await serviceDeleteModal.confirm.click();

		assert.ok(await successFlashSpy.calledWith(expectedMsg), 'Success message displayed');
	});

	// TODO: Fix this test after fixing infinite loader
	skip('it should load more integrations while deleting', async function (assert) {
		await setupModel.call(this);
		this.server.createList('integration', 40, { asset_mapping_settings: { asset_id: +this.model.id } });
		const integrationsCount = A(this.server.db.integrations).filter((item) => item.asset_mapping_settings?.asset_id === +this.model.id).length;

		await renderComponent();
		await serviceDetailsHeader.kebabMenu.click();
		await serviceDetailsHeader.delete.click();
		await settled();

		document.querySelector('.infinity-loader').scrollIntoView();
		await waitUntil(() => {
			return serviceDeleteModal.integrations.length === integrationsCount;
		});

		assert.equal(serviceDeleteModal.integrations.length, integrationsCount, 'Service delete modal should display all integrations');
	});

	test('it should delete the service when there is no integration', async function (assert) {
		await setupModel.call(this);
		const successFlashSpy = spyFlashMessage('success');
    const expectedMsg = this.intl.t('fs.services.status_texts.delete_success');
		this.server.get('/api/_/alert-management/services/:id/integrations', () => ({ integrations: [] }));

		await renderComponent();
		await serviceDetailsHeader.kebabMenu.click();
		await serviceDetailsHeader.delete.click();
		await settled();
		await deleteConfirmationModal.confirm.click();

		assert.ok(await successFlashSpy.calledWith(expectedMsg), 'Success message displayed');
	});

	test('it should fail delete', async function (assert) {
		await setupModel.call(this);
		this.server.delete('/api/_/services/:id', {}, 500);

		await renderComponent();
		await serviceDetailsHeader.kebabMenu.click();
		await serviceDetailsHeader.delete.click();
		await settled();
		await serviceDeleteModal.confirm.click();
		assert.notEqual(A(this.server.db.services).findBy('id', this.model.id).deleted, true, 'Service not deleted');
	});

	test('it should delete service (forever)', async function (assert) {
		await setupModel.call(this, { deleted: true });
		this.sinon.stub(this.router, 'transitionTo');

		await renderComponent();
		await serviceDetailsHeader.deleteForever.click();
		await settled();
		await deleteConfirmationModal.confirm.click();

		assert.ok(this.router.transitionTo.calledWith('services.view.index'), 'Transition to services view');
	});

});

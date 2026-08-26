import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { t } from 'ember-intl/test-support';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import AssociateServicesForm from 'freshservice/tests/pages/components/app-components/status-page/maintenance/associate-services-form';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { getStatusPageWithComponents } from 'freshservice/tests/integration/helpers/status-page';
import { filterServicesComponent } from 'freshservice/utils/modules/status-page/service-group';

module('Integration | Component | app-components/status-page/maintenance/associate-services-form', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		const statusPage = await getStatusPageWithComponents(this);
		const serviceComponents = await statusPage.components;
		const filteredServiceComponents = filterServicesComponent(serviceComponents, () => true);
		this.server.create('change');
		this.change = await this.store.findRecord('change', 1);
		const statusMaintenance = this.server.create("status-maintenance");
		const statusMaintenanceModel = await this.store.findRecord('status-maintenance', statusMaintenance.id, {
      adapterOptions: {
        page_id: statusPage.id,
				channel_id: this.change.id,
				channel_name: 'changes',
      }
    });
		const sinon = getSinonContext();
		setProperties(this, {
			statusPage: statusPage,
			serviceComponents: filteredServiceComponents,
			statusMaintenance: statusMaintenanceModel,
			closeModal: sinon.spy(),
			defaultFieldsWithCustomLabel: { 'change_window': 'Continuity window' },
		});

    await render(hbs`
      <AppComponents::StatusPage::Maintenance::AssociateServicesForm
				@closeModal={{this.closeModal}}
				@changeModel={{this.change}}
				@serviceComponents = {{this.serviceComponents}}
				@statusMaintenance={{this.statusMaintenance}}
				@statusPage = {{this.statusPage}}
				@defaultFieldsWithCustomLabel = {{this.defaultFieldsWithCustomLabel}}
			/>
    `);
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

  test('renders associate services form', async function(assert) {
		assert.expect(2 * AssociateServicesForm.impactedServices.statusServices.length + AssociateServicesForm.impactedServices.statusGroups.length + 4);
		assert.equal(AssociateServicesForm.maintenanceWindowAlert.text, t('fs.changes.maintenance_window.associated_successfully'), 'Maintenance window associated successfully alert is rendered');
		assert.equal(AssociateServicesForm.associateServicesTitle.text, t('fs.status_page.schedule_maintenance.add_services') ,'Associate services form title is rendered');
		assert.ok(AssociateServicesForm.impactedServices.collapseOrExpandAllButton.isHidden, 'collapse-expand all button is hidden in impacted services section');
		assert.ok(AssociateServicesForm.impactedServices.selectAllCheckbox.isHidden, 'select-all checkbox is hidden in impacted services component');
		AssociateServicesForm.impactedServices.statusServices.forEach((statusService) => {
			assert.ok(statusService.checkbox.checked, 'status service is rendered initially in selected state')
			assert.notOk(statusService.statusFilter.isVisible, 'service status filter is not rendered');
		});
		AssociateServicesForm.impactedServices.statusGroups.forEach((statusGroup) => {
			assert.ok(statusGroup.checkbox.checked, 'status group is rendered initially in selected state')
		});
  });

	test('close associate service form modal', async function(assert) {
		await AssociateServicesForm.cancelButton.click();
		assert.ok(this.closeModal.calledOnce, "Associate service form is closed");
	});

	test('associating services save works', async function(assert) {
		const successToaster = spyFlashMessage('success');
		await AssociateServicesForm.saveButton.click();
		assert.ok(
			successToaster.calledOnceWithExactly(t(
				'fs.changes.maintenance_window.window_and_impacted_services_associated',
				{ maintenanceWindowLabel: this.defaultFieldsWithCustomLabel.change_window }
				)),
				'Impacted services are associated successfully'
				);
		assert.ok(this.closeModal.calledOnce, "Associate service form is closed");
	});

	test('associating services save API error scenario works', async function(assert) {
		const errorToaster = spyFlashMessage('danger');
		this.server.invalidError = true;
		await AssociateServicesForm.saveButton.click();
		assert.ok(
			errorToaster.calledOnceWithExactly(t('fs.errors.something_went_wrong')),
			'Unable to associate impacted services to maintenance because of API failure'
			);
		assert.ok(this.closeModal.calledOnce, "Associate service form is closed");
	});
});

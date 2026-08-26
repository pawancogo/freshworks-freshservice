import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { later } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { getServices } from 'freshservice/utils/modules/status-page/service-group';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';

export default class AssociateServicesForm extends Component {
  @service store;
  @service flashMessages;
  @service intl;

  underMaintenanceAttrs = 'class="change-under-maintenance"';

  @reads('args.statusMaintenance') statusMaintenance;
  @reads('args.statusPage') statusPage;
  @reads('args.changeModel') change;

  @tracked selectAllModel = this.store.peekRecord('status-service', '-1');
	@tracked impactedServices = A([this.selectAllModel]);

  /**
	 * Set selected impacted services of the form to the maintenance model
	 */
	setImpactedServices() {
		if (this.impactedServices.firstObject?.id === this.selectAllModel.id) {
			const servicesArray = getServices(
				this.args.serviceComponents,
				'impactedComponents'
			);
      this.statusMaintenance.impactedServices.pushObjects(servicesArray);
		} else {
      this.statusMaintenance.impactedServices.pushObjects(this.impactedServices);
		}

	}

  /**
   * This task will save impacted services to the status maintenance
   */
  @(task(function* () {
    try {
      yield this.statusMaintenance
			.save({
				adapterOptions: {
					page_id: this.statusPage.id,
					channel_name: 'changes',
					channel_id: this.change.id,
          ignoreNotifications: true
				},
			});
      this.flashMessages.success(this.intl.t('fs.changes.maintenance_window.window_and_impacted_services_associated', { maintenanceWindowLabel: this.args.defaultFieldsWithCustomLabel.change_window}));
    } catch {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    } finally {
      // using later to show the flashMessage alert before closing the form
      later(() => {
        this.args.closeModal();
      }, 1000);
    }
	}).drop())
	saveImpactedServices;

  @action
	onSelect(model, isSelected, selectedServices) {
		this.statusMaintenance.send('becomeDirty');
		set(this, 'impactedServices', A([...selectedServices]));
	}

  @action
  async addServicesToSM() {
    this.setImpactedServices();
    await this.saveImpactedServices.perform();
  }

}

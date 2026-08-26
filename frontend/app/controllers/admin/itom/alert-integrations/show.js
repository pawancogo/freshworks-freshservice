import Controller from '@ember/controller';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';

export default class AlertIntegrationsShowController extends Controller {
  queryParams = [ 'service_id' ];

  @service router;
	@service currentAccount;

	get isCustomAlertFieldEnabled() {
		return this.currentAccount.hasTempFeature('itom_alert_custom_fields');
	}

  @action
  navigateToIntegrationsList() {
    this.router.transitionTo(EMBER_ROUTES.alert_integration.index.name);
  }
  @action
  navigateToAdvancedSettings(integration_id) {
    this.router.transitionTo(EMBER_ROUTES.alert_integration.advanced_settings.name, integration_id);
  }

	@action
	navigateToServiceDetails(service_id) {
		this.router.transitionTo(EMBER_ROUTES.services.show.alert_configurations.name, service_id);
	}
}

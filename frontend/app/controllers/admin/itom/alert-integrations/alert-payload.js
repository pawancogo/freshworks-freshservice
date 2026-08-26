import Controller from '@ember/controller';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';

export default class AlertIntegrationsAlertPayloadController extends Controller {
  queryParams = [ 'service_id' ];
	
  @service router;

  @action
	navigateToIntegrationDetails(integration_id) {
		this.router.transitionTo(EMBER_ROUTES.alert_integration.show.name, integration_id);
	}

}

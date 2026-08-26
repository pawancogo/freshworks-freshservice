import Controller from '@ember/controller';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { CUSTOM_SOURCE_NAMES } from 'freshservice/constants/ams/integration';

export default class AlertIntegrationsSourceController extends Controller {
  queryParams = [ 'service_id', 'ref_id' ];

  @service router;
  @service currentAccount;

  @action
  navigateToIntegrationsList(serviceId) {
    if(serviceId) {
      this.router.transitionTo(EMBER_ROUTES.services.show.alert_configurations.name, serviceId);
    }
    else {
      this.router.transitionTo(EMBER_ROUTES.alert_integration.index.name);
    }
  }

  @action
  navigationAfterIntegrationCreated(serviceId, integration) {
		if (integration.email || integration.source.get('name') === CUSTOM_SOURCE_NAMES.webhook) {
      this.router.transitionTo(EMBER_ROUTES.alert_integration.show.name, integration.id, {
        queryParams: {
          service_id: serviceId
        }
      })
    } else {
      this.navigateToIntegrationsList(serviceId);
    }
  }
}

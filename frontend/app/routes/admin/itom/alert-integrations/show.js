import Route from '@ember/routing/route';
import { inject as service } from "@ember/service";

export default class IntegrationRoute extends Route {
	@service("alert-integration") alertIntegration;
	@service currentAccount;

	async model(params){
		if (this.currentAccount.hasTempFeature('itom_alert_custom_fields')) {
			const [integration] = await this.alertIntegration.getIntegrationAndSourceById.perform(params.integration_id);
			return integration;
		}
		return { id: params.integration_id };
	}

}

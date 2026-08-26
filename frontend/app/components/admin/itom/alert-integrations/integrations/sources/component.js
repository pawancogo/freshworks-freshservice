import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { MODULE_URLS } from 'freshservice/utils/common';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';

export default class AdminItomAlertIntegrationsSources extends Component {

	adminHomeUrl = MODULE_URLS.admin_home;
	serviceViewPageRouteName = EMBER_ROUTES.services.show.name;

	@service('services') servicesService;
	@service store;
	@service intl;

	@tracked serviceName = '';

	get breadcrumbs() {
		let items = [];
		const serviceId = this.args.serviceId;
		const serviceName = this.serviceName;
		if (serviceId) {
			items.push({
				title: serviceName,
				testId: "service-id-" + serviceId,
				linkTo: {
					models: [serviceId],
					route: this.serviceViewPageRouteName
				}
			});
		}
		items.push({
			title: this.intl.t("fs.ams.admin.alert_integration.title"),
			testId: "alert-integration-title"
		});
		return items;
	}

	@(task(function* () {
		const serviceId = this.args.serviceId;
		if(serviceId) {
			yield this.servicesService.getServiceWithIds.perform([serviceId]);
			this.serviceName = this.store.peekRecord('service', serviceId).name;
		}
	}).drop()) getServiceName;

	@action
	fetchServiceName(){
		this.getServiceName.perform();
	}
}

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { jsonStringify } from 'freshservice/utils/common';
import { CUSTOM_SOURCE_NAMES } from 'freshservice/constants/ams/integration';
import { MODULE_URLS } from 'freshservice/utils/common';

export default class AdminItomAlertIntegrationsAlertPayloadComponent extends Component {
	adminHomeUrl = MODULE_URLS.admin_home;

	@service store;
	@service router;
    @service intl;
	@service('alert-integration') integrationService;

	@tracked integrationName = '';
	@tracked isLoading = false;

  get breadcrumbs() {
		let items = [];
		items.push({
				title: this.intl.t("fs.ams.admin.alert_integration.title"),
				testId: "alert-integration-title",
				linkTo: {
					route: "admin.itom.alert-integrations",
					models: [],
					query: {}
				},
			}
		);
		if (!this.isLoading) {
			items.push({
					title: this.integrationName,
					testId: "alert-int-name"
			});
		}
		return items;
	}

	get isCustomSource(){
		return this.source && Object.values(CUSTOM_SOURCE_NAMES).includes(this.source.name);
	}

	get serviceId() {
		return this.router.currentRoute.queryParams?.service_id;
	}

  get defaultPayload(){
    return this.integration
			? jsonStringify(this.integration.payload, null, 2)
			: null;
  }

  constructor(){
    super(...arguments);
		this.initTask();
	}

	initTask() {
		this.isLoading = true;
		this.integrationService.getIntegrationAndSourceById.perform(this.args.model.id).then(([integration, source]) => {
			this.integration = integration;
			this.integrationName = integration.name;
			this.source = source;
			this.isLoading = false;
		});
	}

}

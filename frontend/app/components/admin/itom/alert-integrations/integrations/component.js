import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { run } from '@ember/runloop';
import { reads } from 'macro-decorators';
import { INTEGRATIONS_PER_PAGE } from 'freshservice/constants/ams/integration';
import { APP_NAME, URLS } from 'freshservice/constants/app-constants';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { MODULE_URLS } from 'freshservice/utils/common';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { AMS_UTILS } from 'freshservice/utils/ams-utils';

export default class AdminItomAlertIntegrationsList extends Component {
	perPageRecords = INTEGRATIONS_PER_PAGE;
	appName = APP_NAME;
	adminHomeUrl = MODULE_URLS.admin_home;
	integrationRoutes = EMBER_ROUTES.alert_integration;
	alertsRoutes = EMBER_ROUTES.alerts;
	integrationsTask = null;
	linkToFormFields = null;

	@service store;
	@service intl;
	@service router;
	@service flashMessages;
	@service currentAccount;
	@service('alert-integration') integrationService;

	@tracked integrations = A([]);
	@tracked sources = A([]);
	@tracked meta = {};
	@tracked error = false;
	@tracked page = 1;

	@reads('meta.total_count') totalCount;

	// TODO:ITOM:AMS Check and remove if it is not used in the template or component
	get hasServiceAwareness() {
		return this.currentAccount.hasFeature('service_awareness');
	}

	get isIncidentTypeDisabled() {
		return !this.currentAccount.isCurrentWsIncidentEnabled();
	}

	constructor() {
		super(...arguments);
		this.linkToFormFields = `/${workspaceUrlPrefix()}${URLS.FORM_FIELD_URL}`;
		this.integrationsTask = this.integrationService.loadIntegrationsAndSourceList;
		this.loadIntegrations({ page: 1, per_page: this.perPageRecords });
	}

	@action
	loadIntegrations(params = {}) {
		this.integrationsTask.perform(params)
			.then(AMS_UTILS.onIntegrationsLoadSuccess.bind(this))
			.catch(AMS_UTILS.onIntegrationsLoadError.bind(this));
	}
	// TODO:ITOM:AMS Check and remove if it is not used in the template or component
	@action
	editIntegration(integrationId) {
		this.router.transitionTo(this.integrationRoutes.show.name, integrationId);
	}

	@action
	setPageNav(page) {
		this.page = page;
		this.loadIntegrations({ page, per_page: INTEGRATIONS_PER_PAGE });
		run.later(() => window.scrollTo({ top: 0, behavior: 'smooth' }), 100);
	}
}

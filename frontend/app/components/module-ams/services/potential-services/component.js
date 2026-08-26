import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { set, action } from '@ember/object';
import { run } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { LIST_ITEMS_PER_PAGE, DISMISSED_SERVICE_TAB_NAME } from 'freshservice/constants/services/common'

export default class ModuleAmsServicesPotentialServicesComponent extends Component {
	perPageRecords = LIST_ITEMS_PER_PAGE;
  dismissedService = DISMISSED_SERVICE_TAB_NAME;

	@service store;
	@service services;
	@service intl;
	@service('alerts') alertsService;
	@service('alert-integration') integrationService;

	@tracked candidates = A([]);
	@tracked meta = {};
	@tracked page = 1;
  @tracked totalDismissCount;
	@tracked totalCount;

	get isAmsEnabled() {
		return this.alertsService.isAMSEnabled;
	}

	get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.services.title"),
				testId: "go-to-services-list-page",
				linkToPjax: {
					transitionTo: {
						name: "services.view.index"
					}
				}
			},
			{
				title: this.intl.t("fs.services.potential_services.title")
			}
		];
	}

  @(task(function* (page, perPageRecords, type) {
		if(this.isAmsEnabled)	{
			this.page = page;
			const isDismissedService = type === this.dismissedService;
			let integrationIds = {}, mappedIntegrations = [];
			this.page = page;
			this.candidates = yield this.services.getAssetCandidates.perform({ 
				page: page,
				per_page: perPageRecords,
				trashed: isDismissedService || undefined
			});		
			this.meta = this.candidates?.meta;
			this.totalDismissCount = isDismissedService ? this.meta.total_items : this.meta.dismissed_candidates_count;
			this.totalCount = isDismissedService ? this.meta.active_candidates_count : this.meta.total_items;
			this.candidates .forEach((candidate) => {
				integrationIds[candidate.sourceId] = true;
			});
			mappedIntegrations = yield this.integrationService.getIntegrationWithIds.perform(Object.keys(integrationIds), 'services');
			this.filterIntegrations(this.candidates , mappedIntegrations);
			run.later(() => window.scrollTo({ top: 0, behavior: 'smooth' }), 100);
		}
	}).restartable()) loadAssetCandidates;

  filterIntegrations(candidates, mappedIntegrations) {
  candidates.forEach(candidate => {
			let mappedIntegration = mappedIntegrations.find(integration => integration.id == candidate.sourceId);
			if(mappedIntegration) {
				set(candidate, 'integration', mappedIntegration);
			}
		});
  }

	@action
	tabChange(currentTab, targetTab, event) {
		if(!event) return;
		this.loadAssetCandidates.perform(1, this.perPageRecords, currentTab);
	}

	@action
	setPageNav(dismissService, page) {
		this.loadAssetCandidates.perform(page, this.perPageRecords, dismissService);
	}
}
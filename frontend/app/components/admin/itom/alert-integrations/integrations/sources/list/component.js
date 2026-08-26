import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import { gt, reads } from 'macro-decorators';
import { DEFAULT_AGGREGATION_FIELDS, DEFAULT_AGGREGATION_EMAIL_FIELDS, CUSTOM_SOURCE_NAMES } from 'freshservice/constants/ams/integration';
import { SERVICE_MAPPING_TYPE } from 'freshservice/constants/services/common';

export default class AdminItomAlertIntegrationsSourcesList extends Component {

	toolsPerPage = 12;
	sources = [];

	@service intl;
	@service router;
	@service fetch;
  @service flashMessages;
	@service currentAccount;
	@service store;
	@service('alert-integration') integrationService;

	@tracked searchTerm = null;
	@tracked visibleSources = A([]);
	@tracked searchResults = A([]);
	@tracked customVisibleSources = A([]);
	@tracked isOpen = false;

	@gt('searchTerm.length', 0) hasSearchTerm;
	@gt('searchResults.length', 0) hasSearchResults;
	@reads('searchSourcesTask.lastPerformed.isFinished') isSearchCompleted;

	get serviceId() {
		return this.router.currentRoute.queryParams?.service_id;
	}

	get assetRefId() {
		return this.router.currentRoute.queryParams?.ref_id;
	}

	get searchResultsText() {
		if (this.hasSearchTerm && this.isSearchCompleted && this.hasSearchResults){
			if(this.searchResults.length === 1){
				return this.intl.t('fs.common.search_result_found', { count: 1 })
			}else{
				return this.intl.t('fs.common.search_results_found', { count: this.searchResults.length })
			}
		}else{
			return '';
		}
	}

	get toggleViewMoreText(){
		return this.isOpen ? this.intl.t('fs.common.view_less') : this.intl.t('fs.common.view_more');
	}

	// Local search as of now. To be made into search api call + pagination
	@task(function* (searchText) {
		let _searchText = searchText.toLowerCase();
		let filtered = yield this.sources.filter(source => {
			let _sourceName = source.name.toLowerCase();
			if (_sourceName.indexOf(_searchText) > -1) { // searches in name only
				return source;
			}
		});
		this.searchResults = filtered;
	}).drop() searchSourcesTask;

	@task(function* () {
		// Fetch sources to map icons
		yield this.integrationService.getSourceList.perform().then(sources => {
			let sourceList = {};
			sourceList = sources.toArray().reduce((acc,source)=>{
				if(source.name !== "Email" && source.name !== "Webhook"){
						acc.sources.push(source);
				}else{
					acc.customVisibleSources.push(source);
				}
				return acc;
			},{"sources": [], "customVisibleSources": []});

			this.sources = sourceList.sources;
			this.customVisibleSources = sourceList.customVisibleSources.reverse();
			this.visibleSources = this.sources.length > this.toolsPerPage ? this.sources.slice(0,this.toolsPerPage) : this.sources;
		});
	}).drop().cancelOn('deactivate') loadSourcesTask;

	@task(function* (selectedSource) {
		this.modelSchema = this.store.createRecord('integration');
		this.modelSchema.sourceId = selectedSource.id;
		this.modelSchema.name = selectedSource.name;
		this.modelSchema.payload = selectedSource.payload;

		if(selectedSource.name === CUSTOM_SOURCE_NAMES.email){
      this.modelSchema.alertAggregationFields = DEFAULT_AGGREGATION_EMAIL_FIELDS;
		}else{
      this.modelSchema.alertAggregationFields = DEFAULT_AGGREGATION_FIELDS;
		}
		if(this.serviceId) {
			this.modelSchema.assetMappingSettings = {
				type: SERVICE_MAPPING_TYPE.DEFAULT_MAPPING,
				asset_id: this.serviceId,
				asset_ref_id: this.assetRefId,
				module_name: 'services'
			};
		}

		yield this.modelSchema
        .save()
        .then((integration) => {
					this.onSaveSuccess(integration)})
        .catch(() => this.onSaveFailure());
	}).drop().cancelOn('deactivate') createAlertIntegration;

	constructor() {
		super(...arguments);
		this.searchTerm = '';
		this.loadSourcesTask.perform();
	}

	onSaveSuccess(integration) {
		this.flashMessages.success(this.intl.t('fs.ams.admin.integration.status_texts.creation_success'));
		this.integrationService.createdIntegration = integration.id;
		this.args.navigateOnSuccess(this.serviceId, integration);
	}

	onSaveFailure() {
		let errorMsg = this.intl.t('fs.errors.something_went_wrong');
		this.flashMessages.danger(errorMsg);
	}

	@action
	triggerSearch(searchText = null) {
		this.searchTerm = searchText;
		this.searchResults = A([]);
		this.searchSourcesTask.cancelAll();
		this.searchSourcesTask.perform(searchText);
	}

	@action
	onSearchInputClear() {
		this.searchTerm = '';
		this.searchResults = A([]);
		this.isOpen = false;
		this.visibleSources = this.sources.slice(0,this.toolsPerPage);
	}

	@action
	backBtnAction() {
		this.args.navigateOnBack(this.serviceId);
	}

	@action
	proceedWithSourceSelection(selectedSource) {
		this.createAlertIntegration.perform(selectedSource);
	}

	@action
	createNewWebhook() {
		const source = this.customVisibleSources.find((source) => source.name == CUSTOM_SOURCE_NAMES.webhook);
		this.proceedWithSourceSelection(source);
	}

	@action
	toggleViewMore(){
		//TODO: if total number of sources crosses 50 then we need change loading behaviour to pagination or scalable solution.
		this.visibleSources = this.isOpen ? this.sources.slice(0,this.toolsPerPage): this.sources;
		this.isOpen = !this.isOpen;
	}
}

import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { A } from '@ember/array';

export default class FederatedSharepointTabsSettingsComponent extends Component {
	@service store;
	@service intl;
	@service flashMessages;
	@service infinity;

	@tracked sites = A([]);
	@tracked skipToken = null;

	get model(){
		return this.args.model;
	}

	get isLoading(){
		return this.args.fetchSyncHistories.isRunning || this.saveSites.isRunning;
	}

	get showCancelButton(){
		return this.showConfigPage && this.sites.length && this.syncHistory;
	}

	get isSaveBtnDisabled(){
		if(this.loadNextSites.isRunning || !this.sites.length){
			return false;
		}
		return !this.model.siteIds.length || !this.model.hasDirtyAttributes;
	}

	get syncHistory(){
		return this.args.syncHistories?.length && this.args.syncHistories[0];
	}

	get showConfigPage(){
		return this.args.showConfigPage;
	}

	get updateSettingsPage(){
		return this.args.updateSettingsPage
	}

	constructor(){
		super(...arguments);
		this.loadSites.perform();
	}

	/**
		 *  @param {InfinityModel}  response  -  instance of InfinityModel class
		 *  Initially, this.sites is an empty ember array, so we override it with response
		 *  On loading next set of sites, now we already have the infinityModel instance we just need to update the next set of sites into the existing model instance and hence we have to convert the response to array ( we will get array of site model)
		 */
	updateSitesIntoInfinityModel(response) {
		if(this.sites.length){
				this.sites.pushObjects(response.toArray());
		}
		else{
				this.sites = response; // type of InfinityModel
		}
	}

	updateInfinityModelAttributes() {
		set(this, 'sites.canLoadMore', Boolean(this.skipToken));
		set(this, 'sites.reachedInfinity', Boolean(!this.skipToken));
	}

	@(task(function *() {
		let response = yield this.model.save().catch(error=>{
			console.error('error saving sites', error);
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		return response;
	})).restartable() saveSites;

	@(task(function *() {
		const res = yield this.loadNextSites.perform();
		if(!res){
			this.updateSettingsPage(true);
		}
	})).restartable() loadSites;

	@(task(function *() {
		const res = yield this.infinity.model('site', {
			sharepointConnectorId: this.args.model.id,
			skip_token: this.skipToken
		}).catch((error) => {
			/* eslint-disable no-console */
			console.error('error fetching sites model', error);
		});
		
		// If we don't have any sites but we have skip_token, we can call loadNextSites again
		if(!res?.length && res?.meta?.skip_token){
			this.skipToken = res.meta.skip_token;
			return this.loadNextSites.perform();
		}

		// If we have sites and skipToken, update the InfinityModel with the response
		if(res?.length) {
			this.skipToken = res.meta?.skip_token;
			this.updateSitesIntoInfinityModel(res);
			this.updateInfinityModelAttributes();
			return res;
		}
	})).restartable() loadNextSites;

	@action
	async onSaveAndProceed(){
		const saveSitesRes = await this.saveSites.perform();

		if(saveSitesRes){
			await this.args.fetchSyncHistories.perform(true);
		}

	}

	@action
	onEditSettingsClick(){
		this.updateSettingsPage(true);
	}

	@action
	onCancelBtnClick(){
		this.model.rollbackAttributes();
		this.updateSettingsPage(false);
	}

	@action
	async loadMoreSites(sites) {
		/**
		 * skip_token in the query param should get updated everytime to lazy load sites
		 * On using the traditional infinity model approach, skip_token is not getting tracked i.e new skip_token value is not getting passed in the url, hence we track the skip_token value in this component and manually invoke the task to fetch and update next set of sites into the InfinityModel, and manually update InfinityModel properties - canLoadMore and reachedInfinity .
		 */
		 sites.canLoadMore && this.loadNextSites.perform();
		
	}

}

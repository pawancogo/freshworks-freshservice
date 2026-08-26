import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { MAX_SITES_COUNT, NEARING_MAX_SITES_COUNT } from 'freshservice/constants/federated/sharepoint';

export default class SharepointSitesToSyncComponent extends Component {
	@tracked filteredSites =  this.sites;
	@tracked isSitesNearingInfoClosed = false;
	maxSitesCount = MAX_SITES_COUNT;
	@tracked searchTerm='';

	get hasSitesSelection(){
		return this.filteredSitesSelectionCount!==0 && this.filteredSitesSelectionCount!== this.filteredSites.length;
	}

	get filteredSitesSelectionCount(){
		return this.filteredSites.filter(site=>site.checked).length;
	}

	get selectedSitesCount(){
		return this.model.siteIds.length;
	}

	get isSelectAllChecked(){
		return this.filteredSites.length && this.filteredSitesSelectionCount === this.filteredSites.length;
	}

	get showSitesNearingInfo(){
		return !this.isSitesNearingInfoClosed && this.selectedSitesCount >= NEARING_MAX_SITES_COUNT && this.selectedSitesCount < this.maxSitesCount;
	}

	get showSiteLimitError(){
		return this.model.siteIds.length > this.maxSitesCount;
	}

	get model(){
		return this.args.model;
	}

	get sites(){
		return this.args.sites;
	}

	get canLoadMoreSites() {
		return this.sites.length && this.sites.canLoadMore && !this.searchTerm;
	}

	@action
	toggleSelectAll(event){
		const value = event.currentTarget.checked;
		let siteIds = [...this.model.siteIds];
		const filteredSiteIds = this.filteredSites.map(site=>site.id);
		if(value){
			siteIds.push(...filteredSiteIds)
			siteIds = [...new Set(siteIds)];
		}
		else{
			siteIds = siteIds.filter(site => !filteredSiteIds.includes(site))
		}
		this.model.set('siteIds', siteIds);
		
	}

	@action
	onSearchSite(searchKey){
		if(!searchKey.trim()){
			this.filteredSites = this.sites;
			return;
		}
		searchKey = searchKey.trim().toLowerCase();
		this.filteredSites = this.sites.filter(site=>site.displayName?.toLowerCase().includes(searchKey))
	}

	@action
	onClearSearch(){
		this.filteredSites = this.sites;
	}

	@action
	closeSitesNearingInfo(){
		this.isSitesNearingInfoClosed = true;
	}

	@action
	didInlineErrorInsert(element){
		this.args.setInlineErrorElement(element);
	}
}

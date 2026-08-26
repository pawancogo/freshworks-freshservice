import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
export default class FederatedSharepointTabsSettingsSelectedSitesComponent extends Component {

	@service intl;
	get model(){
		return this.args.model;
	}

	get sitesModel(){
		return this.args.sites;
	}

	get displaySites() {
		return this.sitesModel.filter(site => this.model.siteIds.includes(site.id));
	}

	get shouldDisplayShowMore() {
		return this.displaySites.length < this.model.siteIds.length;
	}

	get remainingSitesCount() {
		return this.model.siteIds.length - this.displaySites.length;
	}

	get displaySitesText() {
		const selectedSiteText = `${this.remainingSitesCount} ${this.intl.t("fs.federated.sharepoint.sites")}`
    return `${this.displaySites.length ? '+ ' : ''}${selectedSiteText}`
  }

}

import Model, { attr, belongsTo } from '@ember-data/model';
export default class SiteModel extends Model {
	@attr('string') displayName;
	@attr('string') url;

	@attr('string') sharepointConnectorId;
	@belongsTo('sharepoint-connector', { async: false, inverse: null }) sharepointConnector;


	/**
	 * Using getter and setter to map selected sites to sharepointConnector model
	 * A site is checked if that site is present in sharepoint connnector sites
	 * On checking  a site we map / un-map the respective site to the sharepoint connector model
	 */
	get checked(){
			return Boolean(this.sharepointConnector.siteIds.includes(this.url));
	  }

	set checked(value){
		let siteIds = [...this.sharepointConnector.siteIds];
		if(value){
			siteIds.push(this.url);
		}
		else{
			siteIds = siteIds.filter(site => this.url !== site)
		}
		this.sharepointConnector.set('siteIds',siteIds);
	}

}

import Model, { attr } from '@ember-data/model';
import { memberAction } from 'ember-api-actions';

export default class SharepointConnectorModel extends Model {

	@attr('string', { readOnly: true }) domain;

	@attr('raw', {
		defaultValue() {
			return [];
		}, 
	}) siteIds;

	/**
	 * @type: GET
	 * @url: '/sharepoint-connectors/:id/sync-history'
	 * @description: Fetch sync history list
	 */
	fetchSyncHistories = memberAction({
		path: 'sync-history',
		type: 'get',
		urlType: 'findRecord',
  });

}

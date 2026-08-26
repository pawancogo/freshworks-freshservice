import Controller from '@ember/controller';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { DEFAULT_QUERY_PARAM_VALUES } from 'freshservice/constants/assets/asset-list-view';
import { CLOUD_ASSET_REF_ID, MODULE_CONFIG } from 'freshservice/constants/assets/cloud-assets-list-view';

export default class CloudAssetsViewShowController extends Controller {
    @service router;
    @service('assets') assetsService;

    queryParams = ['page', 'order_by', 'order_type', 'query_hash'];
    moduleConfig = MODULE_CONFIG;
    assetRefId = CLOUD_ASSET_REF_ID;

    @tracked page;
    @tracked order_by;
    @tracked order_type;
    @tracked query_hash;

    /**
	 * Function: resetViewQueryParams
	 *
	 * When a view is created, it is transitioned to new route, thus old view queryHash if applied is
	 *	persisted in link href. So the queryHash is reset to empty string before transitioning to new route.
	 *
	 */
	@action
	resetViewQueryParams() {
		this.page = DEFAULT_QUERY_PARAM_VALUES.page;
		this.order_by = DEFAULT_QUERY_PARAM_VALUES.order_by;
		this.order_type = DEFAULT_QUERY_PARAM_VALUES.order_type;
        this.query_hash = null;
		this.assetsService.queryParams = DEFAULT_QUERY_PARAM_VALUES;
        this.assetsService.queryHash = null;
	}

    /**
     * Function: updateIndexPage
     *
     * updateIndexPage is trigged when queryParams are changed from UI, this will directly hit index route
     * queryParams and moduleView should be updated before this function is called
     *
     */
    @action
    updateIndexPage() {
        const queryParams = this.assetsService.queryParams;
        const queryHash = this.assetsService.queryHash;
        if (queryHash?.length) {
            queryParams.query_hash = queryHash;
        } else {
            queryParams.query_hash = null;
        }
        this.router.transitionTo(MODULE_CONFIG.viewRoute, this.assetsService.moduleView, { queryParams });
    }
}

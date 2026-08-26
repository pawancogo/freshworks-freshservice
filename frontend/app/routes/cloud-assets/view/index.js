import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { MODULE_CONFIG } from 'freshservice/constants/assets/cloud-assets-list-view';
import { DEFAULT_QUERY_PARAM_VALUES } from 'freshservice/constants/assets/asset-list-view';
import { isObjectEmpty } from 'freshservice/utils/common';
import { getQueryParams, updateQueryParams } from 'freshservice/utils/module-view';
export default class CloudAssetsViewShowRoute extends Route {
    @service('assets') assetsService;
    @service router;
    
    /**
     * @description Update the module view and retrieve the query params from transition / store
     */
    beforeModel(transition) {
        const pathName = this.router.location.getURL().split('?')[0];
		const view = pathName.split('cloud-assets/view/')[1];
        // update view
        this.assetsService.moduleView = view;

        const queryParamsFromStore = getQueryParams(this.assetsService, 'queryHash', 'queryParams');
        let queryParams = transition.to.queryParams;

        if(isObjectEmpty(queryParams) && queryParamsFromStore.isPresent) {
            queryParams = queryParamsFromStore.params;
        } else if(!isObjectEmpty(queryParams)) {
            updateQueryParams(this.assetsService, 'queryHash', 'queryParams', queryParams);
        } else {
            // set default queryParams
            queryParams = {...DEFAULT_QUERY_PARAM_VALUES};
            this.assetsService.queryParams = queryParams;
        }

        return this.transitionTo(MODULE_CONFIG.viewRoute, this.assetsService.moduleView, { queryParams });
    }
}

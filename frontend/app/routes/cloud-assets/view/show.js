import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class CloudAssetsViewShowRoute extends Route {
    @service('assets') assetsService;

    queryParams = {
        page: { refreshModel: true },
        order_by: { refreshModel: true },
        order_type: { refreshModel: true },
        query_hash: { refreshModel: true }
    };

    model(params) {
        return {
            viewList: this.assetsService.getViews(),
            view: params.view,
            params: {
                page: params.page,
                order_by: params.order_by,
                order_type: params.order_type,
                query_hash: params.query_hash
            }
        }
    }
}

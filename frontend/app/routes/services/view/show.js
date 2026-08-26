import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { isEmpty } from '@ember/utils';
import { MODULE_CONFIG } from 'freshservice/constants/services/module-config';

export default class ItomServicesIndexRoute extends Route {
	@service currentAccount;
	@service('services') servicesService;

	queryParams = {
		page: { refreshModel: true },
		per_page: { refreshModel: true },
		order_by: { refreshModel: true },
		order_type: { refreshModel: true },
		query_hash: { refreshModel: true },
		search: { refreshModel: true }
	};

	shouldReloadForm(viewId, reload) {
		if(this.servicesService.viewSelected?.view !== viewId) {
			this.servicesService.isViewLoading = reload;
		}
	}

	getView(viewId) {
		// temp hack
		this.shouldReloadForm(viewId, true);
		const view = this.servicesService.getViewModel(viewId);
		this.shouldReloadForm(view.id, false);

		// update view in localstorage when view is changed or loaded initially
		if (view) {
			this.servicesService.viewSelected = view.id;
		}
		return view;
	}

	model(params) {
		this.servicesService.viewQueryHash = params.query_hash;
		const view = this.getView(params.view);
		// when params are modified on the same view from client
		let allowedParams = MODULE_CONFIG.queryParams;
		let param;
		for (param in params) {
			if (allowedParams.includes(param) && !isEmpty(params[param])) {
				this.servicesService.pageParamsPref = { ...this.servicesService.pageParamsPref, [param]: params[param] };
			}
		}
		return { params, view };
	}
}

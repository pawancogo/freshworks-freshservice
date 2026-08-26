import Route from '@ember/routing/route';

import { isEmpty, isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';

import { MODULE_CONFIG } from 'freshservice/constants/services/module-config';
import { getQueryParams, updateQueryParams, getUrlParams } from 'freshservice/utils/module-view';

export default class ServicesViewIndexRoute extends Route {

	@service('services') servicesService;

	get queryParamsFromSession() {
		return getQueryParams(this.servicesService, 'viewQueryHash', 'pageParamsPref');
	}

	get queryParamsFromStorage() {
		return getQueryParams(this.servicesService, 'viewQueryHashFromStorage', 'pageParamsPrefFromStorage');
	}

	updateQueryParamsInSession(view, action, params = null) {
		if (action === 'update') {
			updateQueryParams(this.servicesService, 'viewQueryHash', 'pageParamsPref', params);
		} else {
			this.servicesService.clearPageParams();
			this.servicesService.clearViewQueryHash();
			this.servicesService.clearViewSelected();
		}
		this.servicesService.viewSelected = view;
	}

	beforeModel() {
		let savedView = this.servicesService.viewSelected;
		let currentView = window.location.pathname.split('services/view/')[1];

		let params = this.queryParamsFromSession;
		let currentParams = getUrlParams();

		if (isEmpty(currentView) && isPresent(savedView?.view)) {
			// CASE 1: Pjax with queryParams
			if (params.isPresent) {
				this.transitionTo(MODULE_CONFIG.viewRoute, savedView.view, { queryParams: params.params });
			}
			// CASE 2: Pjax without queryParams
			else {
				this.transitionTo(MODULE_CONFIG.viewRoute, savedView.view);
			}
		}
		else if (isPresent(currentView)) {
			this.updateQueryParamsInSession(currentView, 'clear');
			// CASE 3: Override url with queryParams
			if (currentParams.isPresent) {
				this.updateQueryParamsInSession(currentView, 'update', getUrlParams().params);
				this.transitionTo(MODULE_CONFIG.viewRoute, currentView, { queryParams: this.queryParamsFromSession.params });
			}
			// CASE 4: Override url without queryParams
			else {
				this.transitionTo(MODULE_CONFIG.viewRoute, currentView);
			}
		}
		// CASE 5: New Session (all tabs closed)
		else {
			let savedViewFromStorage = this.servicesService.viewSelectedFromStorage;
			let savedParamsFromStorage = this.queryParamsFromStorage;
			if (isPresent(savedViewFromStorage?.view)) {
				// CASE 5.1: Previous active view with queryParams
				if (savedParamsFromStorage?.isPresent) {
					this.updateQueryParamsInSession(savedViewFromStorage.view, 'update', savedParamsFromStorage.params);
					this.transitionTo(MODULE_CONFIG.viewRoute, savedViewFromStorage.view, { queryParams: savedParamsFromStorage.params });
				}
				// CASE 5.2: Previous active view without queryParams
				else {
					this.transitionTo(MODULE_CONFIG.viewRoute, savedViewFromStorage.view);
				}
			}
			// CASE 6: Incognito mode
			else {
				this.transitionTo(MODULE_CONFIG.viewRoute, MODULE_CONFIG.defaultView);
			}
		}
	}
}
/**
 * Most of the things used in ticket/view/index.js file, need to do cleanup in this file
 */


import Route from '@ember/routing/route';
import { isEmpty, isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';

import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';
import { getQueryParams, updateQueryParams, getUrlParams } from 'freshservice/utils/module-view';

export default class TasksViewIndexRoute extends Route {
	@service('tasks') tasksService;
	@service router;

	get queryParamsFromSession() {
		return getQueryParams(this.tasksService, 'viewQueryHash', 'pageParamsPref');
	}

	get queryParamsFromStorage() {
		return getQueryParams(this.tasksService, 'viewQueryHashFromStorage', 'pageParamsPrefFromStorage');
	}

	updateQueryParamsInSession(view, action, params = null) {
		if (action === 'update') {
			updateQueryParams(this.tasksService, 'viewQueryHash', 'pageParamsPref', params);
		} else {
			this.tasksService.clearPageParams();
			this.tasksService.clearViewQueryHash();
			this.tasksService.clearSelectedView();
		}
		this.tasksService.selectedView = view;
	}

	beforeModel() {
		const savedView = this.tasksService.selectedView;

		// Usage of `window.location` via `ember-window-mock` is not consistent in test mode
		// as it reflects only the test suite url and not that of the app, thus failing the tests that involve url parsing.
		// Hence this approach is taken for consistent results.
		const pathName = this.router.location.getURL().split('?')[0];

		const currentView = pathName.split('tasks/view/')[1];

		if (isEmpty(currentView) && isPresent(savedView?.view)) {
			let params = this.queryParamsFromSession;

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
			let currentParams = getUrlParams();
			this.updateQueryParamsInSession(currentView, 'clear');

			// CASE 3: Override url with queryParams
			if (currentParams.isPresent) {
				this.updateQueryParamsInSession(currentView, 'update', currentParams.params);
				this.transitionTo(MODULE_CONFIG.viewRoute, currentView, { queryParams: this.queryParamsFromSession.params });
			}
			// CASE 4: Override url without queryParams
			else {
				this.transitionTo(MODULE_CONFIG.viewRoute, currentView);
			}
		}
		// CASE 5: New Session (all tabs closed)
		else {
			let savedViewFromStorage = this.tasksService.selectedViewFromStorage;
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

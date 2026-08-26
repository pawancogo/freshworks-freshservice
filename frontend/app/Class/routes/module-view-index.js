import Route from '@ember/routing/route';
import { getOwner } from '@ember/application';
import { pluralize } from 'ember-inflector';
import { isEmpty, isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { assert } from '@ember/debug';

import { getQueryParams, updateQueryParams, getUrlParams } from 'freshservice/utils/module-view';

/**
 * @public
 * @class ModuleViewIndexRoute
 * @extends {Route}
 * @description
 *  - Parent route file for a module view index route (ex: /a/problems/view)
 *  - Contains multiple conditional redirection based on the query params.
 *  - Also, handles the query params from the storages (local, session)
 *  - To be extended by all view-index routes of a module (PCR)
 */
export default class ModuleViewIndexRoute extends Route {
	@service router;
	@service cookies;

	moduleService = null;

	constructor(options, ...args) {
		// Assert mandatory params
		assert(
			'moduleConfig data is required to load module view index route',
			isPresent(options.moduleConfig)
		);

		assert(
			'module data is required to load module view index route',
			isPresent(options.module)
		);

		super(...args);

		const { module, moduleConfig } = options;

		this.module = module;
		this.moduleConfig = moduleConfig;

		this.modulePlural = pluralize(module);
		this.moduleService = getOwner(this).lookup(`service:${this.modulePlural}`);
	}

	get _queryParamsFromSession() {
		return getQueryParams(this.moduleService, 'viewQueryHash', 'pageParamsPref', 'viewAdvancedQueryHash');
	}

	get _queryParamsFromStorage() {
		return getQueryParams(this.moduleService, 'viewQueryHashFromStorage', 'pageParamsPrefFromStorage', 'viewAdvancedQueryHashFromStorage');
	}

	_updateValuesInModuleSession(view, action, params = null) {
		if (action === 'update') {
			updateQueryParams(this.moduleService, 'viewQueryHash', 'pageParamsPref', params, 'viewAdvancedQueryHash');
		} else {
			this.moduleService.clearPageParams();
			this.moduleService.clearViewQueryHash();
			this.moduleService.clearViewSelected();
		}
		this.moduleService.viewSelected = view;
	}

	beforeModel() {
		const savedView = this.moduleService.viewSelected;

		// Usage of `window.location` via `ember-window-mock` is not consistent in test mode
		// as it reflects only the test suite url and not that of the app, thus failing the tests
		// that involve url parsing. Hence this approach is taken for consistent results.
		const pathName = this.router.location.getURL().split('?')[0];

		const currentView = pathName.split(`${this.moduleConfig.modulePath || this.modulePlural}/view/`)[1]; // ex: /problems/view/all

		let params = this._queryParamsFromSession;
		let currentParams = getUrlParams();

		if (isEmpty(currentView) && isPresent(savedView?.view)) {

			// CASE 1: Pjax with queryParams
			if (params?.isPresent) {
				this.transitionTo(this.moduleConfig.viewRoute, savedView.view, {
					queryParams: params.params
				});
			}

			// CASE 2: Pjax without queryParams
			else {
				this.transitionTo(this.moduleConfig.viewRoute, savedView.view);
			}
		} else if (isPresent(currentView)) { //refresh scenario (editing the current url)
			this._updateValuesInModuleSession(currentView, 'clear');

			// CASE 3: Override url with queryParams
			if (currentParams?.isPresent) {
				this._updateValuesInModuleSession(currentView, 'update', getUrlParams().params);

				this.transitionTo(this.moduleConfig.viewRoute, currentView, {
					queryParams: this._queryParamsFromSession.params
				});
			}
			// CASE 4: Override url without queryParams
			else {
				this.transitionTo(this.moduleConfig.viewRoute, currentView);
			}
		}

		// CASE 5: New Session (all tabs closed)
		else {
			let savedViewFromStorage = this.moduleService.viewSelectedFromStorage;
			let savedParamsFromStorage = this._queryParamsFromStorage;
			let savedViewFromCookies = this.cookies.read(`${this.module}s_filter_name`);

			if (isPresent(savedViewFromStorage?.view)) {

				// CASE 5.1: Previous active view with queryParams
				if (savedParamsFromStorage?.isPresent) {
					this._updateValuesInModuleSession(savedViewFromStorage.view, 'update', savedParamsFromStorage.params);

					this.transitionTo(this.moduleConfig.viewRoute, savedViewFromStorage.view, {
						queryParams: savedParamsFromStorage.params
					});
				}

				// CASE 5.2: Previous active view without queryParams
				else {
					this.transitionTo(this.moduleConfig.viewRoute, savedViewFromStorage.view);
				}
			} else if(isPresent(savedViewFromCookies)) { // CASE 6: Read from cookies
				this.moduleService.legacyHasUnSavedFilter = true;
				this.transitionTo(this.moduleConfig.viewRoute, savedViewFromCookies);
			}
			// CASE 7: Incognito mode
			else {
				this.transitionTo(this.moduleConfig.viewRoute, this.moduleConfig.defaultView);
			}
		}
	}
}

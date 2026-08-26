import { getOwner } from '@ember/application';
import Route from '@ember/routing/route';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { pluralize } from 'ember-inflector';

import { updateDefaultQueryHash, handleDepartmentSearch } from 'freshservice/utils/module-view';
import { moduleListPageFeatures } from 'freshservice/utils/module-view';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { run } from '@ember/runloop';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/activities/module-config';

const ERROR_CODES = [HTTP_STATUS_CODES.NotFound, HTTP_STATUS_CODES.Forbidden];

// This route is indentical to the ModuleViewShowRoute class but with _shouldReloadForm (handled on react side) and legacyHasUnSavedFilter (not required) code removed.
export default class JourneysActivitiesViewShowRoute extends Route {
  
	@service store;
	@service flashMessages;
	@service currentAccount;

	module = '';
	modulePlural = '';
	moduleConfig = {};
	moduleService = null;
	queryParams = {
		page: { refreshModel: true },
		per_page: { refreshModel: true },
		order_by: { refreshModel: true },
		order_type: { refreshModel: true },
		query_hash: { refreshModel: true },
		advanced_query_hash: { refreshModel: true },
		default_query: { refreshModel: true },
	};
	moduleListPageFeatures = {};
	hasAdvancedFiltersFeature = false;

	constructor(...args) {
		super(...args);

		this.module = MODULE_CONFIG.module;
		this.modulePlural = pluralize(MODULE_CONFIG.module);
		this.moduleConfig = MODULE_CONFIG;
		this.moduleListPageFeatures = moduleListPageFeatures(this.module, this.currentAccount);
		this.hasAdvancedFiltersFeature = this.moduleListPageFeatures?.hasSearchPlatformSupport && this.moduleListPageFeatures?.hasAdvancedFiltersFeature;

		this.moduleService = getOwner(this).lookup(`service:${this.modulePlural}`);
	}

	async _loadView(viewId, handleFailure) {
		return await this.store
			.findRecord(this.moduleConfig.moduleViewModel, viewId, { reload: true })
			.catch(handleFailure.bind(this));
	}

	_isNavigatedFromDashboard(params) {
		return +params.default_query === 1;
	}

	async _getView(viewId) {

		const handleFailure = (e) => {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));

			//if view findRecord fails, set default view as viewSelected
			this.moduleService.clearViewQueryHash();
			this.moduleService.clearPageParams();
			this.moduleService.viewSelected = this.moduleConfig.defaultView;

			const errorStatusCode = +e?.errors?.[0]?.status;

			if (errorStatusCode && ERROR_CODES.includes(errorStatusCode)) {
				const unKnownRecord = this.store.peekRecord(this.moduleConfig.moduleViewModel, viewId);

				if (unKnownRecord) {
					this.store.unloadRecord(unKnownRecord);
				}
			}

			this.transitionTo(this.moduleConfig.viewRoute, this.moduleConfig.defaultView);
		}

		const view = await this._loadView(viewId, handleFailure);
		run.next(() => {
			if (view) {
				this.moduleService.viewSelected = view.id;
			}
		})

		return view;
	}

	/**
	 * Returning params along with view
	 *
	 * @param {Object} params
	 * @returns {Object} Returns the same params & selected view
	 */
	async model(params, transition) {
		let view;
		if (this._isNavigatedFromDashboard(params)) {
			view = await this._getView(params.view, transition);
			updateDefaultQueryHash(params, view, this.moduleService, this.module, this.hasAdvancedFiltersFeature);
		} else {
			this.moduleService.viewSelected = params.view;
		}

		// The resetQueryParams in controller resets the query params but the change is not reflected in the url. So we need to wait for the next run loop to get the reset query params
		return new Promise((resolve) => {
			run.next(() => {
				resolve({ params, view });
			});
		});
	}

	afterModel({ params, view }) {
		if (this._isNavigatedFromDashboard(params)) { //Dashboard redirection case
			handleDepartmentSearch(this.currentAccount, this.moduleService, this.hasAdvancedFiltersFeature, ((isPresent(params.advanced_query_hash) || view.advancedQueryHash) ? true : false));
			/* 
				the moduleService.viewAdvancedQueryHash/viewQueryHash will have the filter-view's query/AdvQueryHash + [ categorised by 'field' ] condition query from dashboard widget
				this manipulation would have been done by 'updateDefaultQueryHash' method
			*/
			if (view) {
				// update query_hash in params as well to persist in the url.
				// We don't use default_query=1 in activities list component(in react), it will get all query hash from the url.
				if (this.hasAdvancedFiltersFeature) {
					if (view.advancedQueryHash) {//If it is an advanced filter view
						view.advancedQueryHash = this.moduleService.viewAdvancedQueryHash;
						view.queryHash = null;
						params.advanced_query_hash = JSON.stringify(this.moduleService.viewAdvancedQueryHash);
					} else {//If it is a basic filter view
						view.queryHash = this.moduleService.viewQueryHash;
						view.advancedQueryHash = null;
						params.query_hash = JSON.stringify(this.moduleService.viewQueryHash);
					}
				} else {
					view.queryHash = this.moduleService.viewQueryHash;
					params.query_hash = JSON.stringify(this.moduleService.viewQueryHash);
				}
			}
		} else if (isPresent(params.advanced_query_hash) || isPresent(params.query_hash)) {
			/*
			* //Cases : 
			*	1. After apply filter button click  
			*	2. browser back button click to an unsaved filter 
						- the moduleService.viewQueryHash/viewAdvancedQueryHash will 
							= be empty(after a view) 
							= or stale (with prev page query params)
			*/
			handleDepartmentSearch(this.currentAccount, this.moduleService, this.hasAdvancedFiltersFeature, isPresent(params.advanced_query_hash));
			if (view && this.moduleService) {
				if (isPresent(params.advanced_query_hash)) {
					// browser back button click to an unsaved filter
					this.moduleService.viewAdvancedQueryHash = params.advanced_query_hash;
					view.advancedQueryHash = JSON.parse(params.advanced_query_hash);
				} else if (isPresent(params.query_hash)) {
					// browser back button click to an unsaved filter
					this.moduleService.viewQueryHash = params.query_hash;
					view.queryHash = JSON.parse(params.query_hash);
				}
			}
		}
	}
}

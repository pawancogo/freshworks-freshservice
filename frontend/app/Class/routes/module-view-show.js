import { getOwner } from '@ember/application';
import Route from '@ember/routing/route';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { pluralize } from 'ember-inflector';

import { updateDefaultQueryHash, handleDepartmentSearch } from 'freshservice/utils/module-view';
import { moduleListPageFeatures } from 'freshservice/utils/module-view';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { run } from '@ember/runloop';

/**
 * @public
 * @class ModuleViewShowRoute
 * @extends {Route}
 * @description - Base class for all the module view show routes (ex: /a/problems/new)
 */
export default class ModuleViewShowRoute extends Route {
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

	constructor(options, ...args) {
		// Assert mandatory params
		assert(
			'moduleConfig data is required to load module view show route',
			isPresent(options.moduleConfig)
		);

		assert(
			'module data is required to load module view show route',
			isPresent(options.module)
		);

		super(...args);

		const { module, moduleConfig } = options;

		this.module = module;										// Ex: 'problem'
		this.modulePlural = pluralize(module); 	// Ex: 'problems'
		this.moduleConfig = moduleConfig;
		this.moduleListPageFeatures = moduleListPageFeatures(this.module, this.currentAccount);
		this.hasAdvancedFiltersFeature = this.moduleListPageFeatures?.hasSearchPlatformSupport && this.moduleListPageFeatures?.hasAdvancedFiltersFeature;

		this.moduleService = getOwner(this).lookup(`service:${this.modulePlural}`); // Ex: `/services/problems.js`
	}

	_shouldReloadForm(viewId, reload) {
		if(this.moduleService.viewSelected?.view !== viewId) {
			this.moduleService.isViewLoading = reload;
		}
	}

	async _loadView(viewId, handleFailure) {
		const adapterOptions = { fetchUnSavedLegacyFilter: this.moduleService.legacyHasUnSavedFilter };
		return await this.store
			.findRecord(this.moduleConfig.moduleViewModel, viewId, { adapterOptions, reload: true })
			.catch(handleFailure.bind(this));
	}

	async _getView(viewId, transition) {

		//To show an shimmer in view query form when we switch views
		this._shouldReloadForm(viewId, true);

		const handleFailure = (e) => {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));

			//if view findRecord fails, set default view as viewSelected
			this.moduleService.clearViewQueryHash();
			this.moduleService.clearPageParams();
			this.moduleService.viewSelected = this.moduleConfig.defaultView;

			if (+e?.errors?.[0]?.status === HTTP_STATUS_CODES.NotFound ||
				+e?.errors?.[0]?.status === HTTP_STATUS_CODES.Forbidden) {
				const unKnownRecord = this.store.peekRecord(this.moduleConfig.moduleViewModel, viewId);

				if (unKnownRecord) {
					this.store.unloadRecord(unKnownRecord);
				}
			}

			this.transitionTo(this.moduleConfig.viewRoute, this.moduleConfig.defaultView);
		}

		const view = await this._loadView(viewId, handleFailure);

			//if we have a unsaved query hash from legacy, abort the current transition, do new transition to update query param in the url
			if (this.moduleService.legacyHasUnSavedFilter && this.moduleService.pageParamsPref && this.moduleService.viewQueryHash) {
				transition.abort();
				this.moduleService.legacyHasUnSavedFilter = false;

				this.transitionTo(this.moduleConfig.viewRoute, viewId, {
					queryParams: {
						order_by: this.moduleService.pageParamsPref.order_by,
						order_type: this.moduleService.pageParamsPref.order_type,
						query_hash: this.moduleService.viewQueryHash
					}
				});
			}

		//TODO: Added this run.next for some delay while updating view visibility to the group where user is not part of the group
		//Once problem list page is complete, have to check below code works fine without this run loop.
		run.next(() => {
			this._shouldReloadForm(view?.id, false);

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
		const view = await this._getView(params.view, transition);
		updateDefaultQueryHash(params, view, this.moduleService, this.module, this.hasAdvancedFiltersFeature);

		return { params, view };
	}

	afterModel({ params, view }) {
		if(+params.default_query === 1) { //Dashboard redirection case
			handleDepartmentSearch(this.currentAccount, this.moduleService, this.hasAdvancedFiltersFeature, ((isPresent(params.advanced_query_hash) || view.advancedQueryHash) ? true : false));
			/* 
				the moduleService.viewAdvancedQueryHash/viewQueryHash will have the filter-view's query/AdvQueryHash + [ categorised by 'field' ] condition query from dashboard widget
				this manipulation would have been done by 'updateDefaultQueryHash' method
			*/
			if(view) {
				if(this.hasAdvancedFiltersFeature) {
					if(view.advancedQueryHash) {//If it is an advanced filter view
						view.advancedQueryHash = this.moduleService.viewAdvancedQueryHash;
						view.queryHash = null;
					} else {//If it is a basic filter view
						view.queryHash = this.moduleService.viewQueryHash;
						view.advancedQueryHash = null;
					}
				} else {
					view.queryHash = this.moduleService.viewQueryHash;
				}
			}
		} else if(isPresent(params.advanced_query_hash) || isPresent(params.query_hash)) { 
			/*
			* //Cases : 
			*	1. After apply filter button click  
			*	2. browser back button click to an unsaved filter 
						- the moduleService.viewQueryHash/viewAdvancedQueryHash will 
							= be empty(after a view) 
							= or stale (with prev page query params)
			*/
			handleDepartmentSearch(this.currentAccount, this.moduleService, this.hasAdvancedFiltersFeature, isPresent(params.advanced_query_hash));
			if(view && this.moduleService) {
				if(isPresent(params.advanced_query_hash)) {
					// browser back button click to an unsaved filter
					this.moduleService.viewAdvancedQueryHash = params.advanced_query_hash;
					view.advancedQueryHash = JSON.parse(params.advanced_query_hash);
				} else if(isPresent(params.query_hash)) {
					// browser back button click to an unsaved filter
					this.moduleService.viewQueryHash = params.query_hash;
					view.queryHash = JSON.parse(params.query_hash);
				}
			}
		}
	}
}

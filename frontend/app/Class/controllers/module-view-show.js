import Controller from '@ember/controller';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';

/**
 * @public
 * @class ModuleViewShowController
 * @extends {Controller}
 * @description - Base class for all the module view show controllers
 */
export default class ModuleViewShowController extends Controller {
	@service currentAccount;
	@service currentUser;
	@service('empty-state') emptyStateService;
	@service flashMessages;
	@service router;

	moduleConfig = {};
	queryParams = {};
	emptyStateConfig = {};

	/**
	 * Defaults
	 */
	@tracked page = 1;
	@tracked per_page = 30;
	@tracked order_by = undefined;
	@tracked order_type = undefined;
	@tracked query_hash = undefined;
	@tracked advanced_query_hash = undefined;
	@tracked default_query = undefined;
	@tracked sampleDataLoaded = false;

	constructor(options, ...args) {
		// Assert mandatory params
		assert(
			'moduleConfig data is required to load module view show controller',
			isPresent(options.moduleConfig)
		);

		super(...args);

		const { moduleConfig, emptyStateConfig } = options;
		this.moduleConfig = moduleConfig;
		this.queryParams = moduleConfig.queryParams;
		this.emptyStateConfig = emptyStateConfig;
	}

	/**
		* Function: showEmptyStateOnLoad
		* Condition to show empty states module
		* If user has manage access for the module
		* If user is in trial period
		* If single workspace mode
		* If module has data loaded
	 */
	get showEmptyStateOnLoad() {
		return this.currentUser.hasAbilities(this.moduleConfig.managePrivilege) &&
		this.emptyStateService.shouldShowEmptyState &&
		!this.currentAccount[this.moduleConfig.hasDataKey] &&
		!this.sampleDataLoaded;
	}

	/**
	 * Function: resetViewQueryParams
	 *
	 * When a view is created, it is transitioned to new route, thus old view queryHash if applied is
	 *	persisted in link href. So the queryHash is reset to empty string before transitioning to new route.
	 *
	 */
	@action
	resetViewQueryParams() {
		this.page = 1;
		this.order_by = undefined;
		this.order_type = undefined;
		this.query_hash = undefined;
		this.advanced_query_hash = undefined;
		this.default_query = undefined;
	}

	@action
	updateIndexPage(queryParams, model) {

		/*
		* Handled for dashboard redirection - default_query should be undefined
		* when query params is applied in list page
		*/
		queryParams['default_query'] = undefined;

		this.router.transitionTo(this.moduleConfig.viewRoute, model.id, { queryParams: queryParams });
	}

	@action
	onSampleDataLoaded() {
		this.sampleDataLoaded = true;
	}
}

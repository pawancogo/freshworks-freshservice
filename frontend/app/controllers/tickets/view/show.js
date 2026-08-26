import Controller from "@ember/controller";

import { action } from "@ember/object";
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';

import { MODULE_CONFIG, EMPTY_STATE_CONFIG, EMPTY_STATE_EMAIL_CONFIG, SERVICE_CATALOG_CONFIG } from 'freshservice/constants/tickets/module-config';
import { PRIMARY_WORKSPACE_DISPLAY_ID, GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class TicketsViewShowController extends Controller {
	@service router;
	@service currentAccount;
	@service currentUser;
	@service('empty-state') emptyStateService;
	@service flashMessages;
    @service intl;

	queryParams = MODULE_CONFIG.queryParams;
	emptyStateConfig = EMPTY_STATE_CONFIG;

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

	/* 
        This method {showEmptyStateOnLoad} has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden component class inside the msp folder.
    */
	/**
	 * Function: showEmptyStateOnLoad
	 * Condition to show empty states module
	 * If user has manage access for the module
	 * If user is in trial period
	 * If single workspace mode
	 * If module has data loaded
	 */
	get showEmptyStateOnLoad() {
		return (
			this.currentUser.hasAbility('manage_tickets') &&
			this.emptyStateService.shouldShowEmptyState &&
			!this.currentAccount.hasAllTicketsData &&
			!this.sampleDataLoaded
		);
	}

    get breadcrumbs() {
        return [
            {
                title: this.intl.t("fs.modules.Tickets"),
                testId: 'tickets-title'
            }
        ];
    }


	constructor() {
		super(...arguments);
		this.updateEmptyStateConfig();
	}

	/**
	 * Update cards in empty state
	 */
	updateEmptyStateConfig() {
		this.emptyStateConfig = EMPTY_STATE_CONFIG;
		if(this.currentAccount.hasFeature('service_catalog')) {
			this.emptyStateConfig.cta.cards.unshift(SERVICE_CATALOG_CONFIG);
		}
		if (this.currentUser.hasAbility('manage_email_settings')) {
			let emailConfig = EMPTY_STATE_EMAIL_CONFIG;
			let emailConfigUrl = emailConfig.url;
			// Select global vs primary workspace based on account mode.
			if (this.currentAccount.msp) {
				emailConfig.url = `/ws/${GLOBAL_WORKSPACE_DISPLAY_ID}${emailConfigUrl}`;
			} else {
				emailConfig.url = `/ws/${PRIMARY_WORKSPACE_DISPLAY_ID}${emailConfigUrl}`;
			}
			this.emptyStateConfig.cta.cards.unshift(emailConfig);
		}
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

	/**
	 * Function: updateIndexPage
	 *
	 * updateIndexPage is trigged when queryParams are changed from UI, this will directly hit the show route
	 * and not the index route
	 */
	@action
	updateIndexPage(queryParams, model) {
		/*
		* Handled for dashboard redirection - default_query should be undefined
		* when queryparams is applied in list page
		*/
		queryParams['default_query'] = undefined;

		this.router.transitionTo(MODULE_CONFIG.viewRoute, model.id, { queryParams: queryParams });
	}

	@action
	onSampleDataLoaded() {
		this.sampleDataLoaded = true;
	}
}

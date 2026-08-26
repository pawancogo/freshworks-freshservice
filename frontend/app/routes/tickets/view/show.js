import Route from '@ember/routing/route';

import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { MODULE_CONFIG } from "freshservice/constants/tickets/module-config";
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { updateDefaultQueryHash, handleDepartmentSearch } from 'freshservice/utils/module-view';

export default class TicketsViewShowRoute extends Route {
	@service store;
	@service('tickets') ticketsService;
	@service intl;
	@service flashMessages;
	@service currentAccount;
	@service ticketsMigrate;

	queryParams = {
		page: { refreshModel: true },
		per_page: { refreshModel: true },
		order_by: { refreshModel: true },
		order_type: { refreshModel: true },
		query_hash: { refreshModel: true },
		advanced_query_hash: { refreshModel: true },
		default_query: { refreshModel: true }
	};

	beforeModel(transition) {
		return new Promise((resolve) => {
			const isMigrated = this.ticketsMigrate.migrateUrlQueryParams(transition);
			if(isMigrated !== true) {
				resolve();
			}
		});
	}

	shouldReloadForm(viewId, reload) {
		if(this.ticketsService.viewSelected?.view !== viewId) {
			this.ticketsService.isViewLoading = reload;
		}
	}

	async getView(viewId) {
		// temp hack
		this.shouldReloadForm(viewId, true);

		let view = await this.store.findRecord(MODULE_CONFIG.moduleViewModel, viewId, { reload: true }).catch((e) => {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			// clear queryparams, pageparams and set default view in localstorage
			this.ticketsService.clearViewQueryHash();
			this.ticketsService.clearPageParams();
			this.ticketsService.viewSelected = MODULE_CONFIG.defaultView;

			if (+e?.errors[0]?.status === HTTP_STATUS_CODES.NotFound || +e?.errors[0]?.status === HTTP_STATUS_CODES.Forbidden) {
				this.transitionTo(MODULE_CONFIG.viewRoute, MODULE_CONFIG.defaultView);
				const unKnownRecord = this.store.peekRecord(MODULE_CONFIG.moduleViewModel, viewId);
				if (unKnownRecord) this.store.unloadRecord(unKnownRecord);
			}
		});

		this.shouldReloadForm(view?.id, false);

		// update view in localstorage when view is changed or loaded initially
		if (view) {
			this.ticketsService.viewSelected = view.id;
		}
		return view;
	}

	/**
	 * Returning params along with view
	 *
	 * @param {Object} params
	 * @returns {Object} Returns the same params & selected view
	 */
	async model(params) {
		let view = await this.getView(params.view);
		updateDefaultQueryHash(params, view, this.ticketsService, MODULE_CONFIG.module, true, this.currentAccount);
		return { params, view };
	}

	afterModel({ params, view }) {
		//If for dashboard redirection case, query hash will be present in url, but we need to combine it with advanced_query_hash(default_query=1 case alone)
		if(isPresent(params.advanced_query_hash) || (params.default_query == '1') && view.advancedQueryHash) {
			handleDepartmentSearch(this.currentAccount, this.ticketsService, true, true);
			view.advancedQueryHash = this.ticketsService.viewAdvancedQueryHash;
		} else if(isPresent(params.query_hash)) {
			handleDepartmentSearch(this.currentAccount, this.ticketsService, true);
			view.queryHash = this.ticketsService.viewQueryHash;
		}
	}
}

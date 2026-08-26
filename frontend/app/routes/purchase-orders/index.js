import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { get, set } from '@ember/object';
import { A } from '@ember/array';
import { jsonStringify } from 'freshservice/utils/common';
import { DEFAULT_FILTER } from 'freshservice/constants/purchase-orders/list-filter';
import { storageFor } from 'ember-local-storage';
import { action } from '@ember/object';

export default class NewRoute extends Route {
	queryParams= {
		dir: {
			refreshModel: true
		},
		sort_by: {
			refreshModel: true
		},
		filter: {
			 refreshModel: true
		},
		page: {
			refreshModel: true
		}
	};

	@service currentUser;

	@storageFor('purchase-orders') localStore;

	mergeParams(params) {
		let serializedParams = {}
		serializedParams['page'] = params.page || 1;
		serializedParams['filter'] =  (params.filter || jsonStringify(DEFAULT_FILTER));

		if (params.sort_by) {
			serializedParams['order_by'] = params.sort_by;
			serializedParams['order_type'] = params.dir ? params.dir : 'asc';
		}
		return serializedParams;
	}

	beforeModel(transition) {
		/**
		 * Check incoming query params and
		 * pick last saved from localStorage, if not present
		 */
		if (!get(this, 'currentUser').hasAbility('view_purchase_orders')) {
			((typeof toastr === 'object') && toastr.error(this.intl.t('fs.errors.generic_error')));
			window.location.href = '/helpdesk/dashboard';
		}

		let queryParams = transition.to.queryParams;

		if (Object.keys(queryParams).length === 0) {
			let localStoreParams = this._getLocalStoreParams();
			let hasLocalStoreParams = A(Object.values(localStoreParams)).compact().length > 0;


			if (hasLocalStoreParams) {
				// transition.abort();
				this.transitionTo("purchase_orders.index", { queryParams: localStoreParams });
				this._updateLocalStore({});
			}
		}
	}

	model(params) {
		let queryParams = this.mergeParams(params);
		this._updateLocalStore(queryParams);

		return this.store.query('purchase-order', queryParams)
			.then(results => ({ purchaseOrders: results, meta: results.get('meta') }))
			.catch(e => ({ purchaseOrders: A([]), meta: { 'total_count': 0 }, error: e }));
	}

	setupController(controller, { purchaseOrders = [], meta = { total_count: 0 } }) {
		super.setupController(controller, purchaseOrders);
		meta.count = meta.total_count;
		controller.set('meta', meta);
		if(controller.get('filter') === null) {
			controller.set('filter', jsonStringify(DEFAULT_FILTER));
		}
	}

	resetController(controller, isExiting) {
		if (isExiting) {
			// isExiting would be false if only the route's model was changing
			controller.setProperties({
				search: null
			});
		}
	}

	_getLocalStoreParams() {
		let qpKey = this.controllerFor("purchase_orders.index").get("qpLocalStoreKey");
		let { dir, filter, page, sort_by } = this.localStore.get(qpKey) || {};

		return { dir, filter, page, sort_by };
	}

	_updateLocalStore(queryParams) {
		let localStoreKey = this.controllerFor('sam.index').get('qpLocalStoreKey');
		let existingLocalStore = this.localStore.get(localStoreKey);

		let isSideBarEnabled = existingLocalStore ? existingLocalStore.isSideBarEnabled : false;

		let { order_type, filter, page, order_by } = queryParams;
		set(this, `localStore.${localStoreKey}`, { dir: order_type, filter , page, sort_by: order_by, isSideBarEnabled });
	}

	@action
	resetPageScroll() {
		window.scrollTo(0, 0);
	}
}

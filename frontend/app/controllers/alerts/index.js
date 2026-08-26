import Controller from '@ember/controller';
import { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';
import { set, action } from '@ember/object';
import { loc } from '@ember/string';
import {
	LIST_COL_CUST_LOCAL_STORE_KEY,
	LIST_QP_LOCAL_STORE_KEY,
} from 'freshservice/constants/ams/list';

export default class AlertsIndexController extends Controller {
	
	isSideBarEnabled = false;

	/**
	 * Supported query params
	 *
	 * 'dir'     : Sort direction ('asc' | 'desc')
	 * 'filter'  : Current filter applied
	 * 'page'    : Current page number
	 * 'sort_by' : Sorting attribute
	 */
	queryParams = ['dir', 'filter', 'page', 'sort_by', 'view'];

	/**
	 * Defaults
	 */
	dir = 'desc';
	filter = null;
	page = 1;
	sort_by = 'updated_at';
	
	@service currentAccount;
	@service currentUser;
	@service router;
	@service('alerts') alertsService;
	
	@storageFor('alerts') localStore;

	constructor() {
		super(...arguments);

		// TODO: Cleanup of this 'defaults', if not required.
		this.defaults = Object.assign({}, {
			dir: this.dir,
			filter: this.filter,
			page: this.page,
			sort_by: this.sort_by
		});
		this._setLocalStoreKeys();
	}

	_setLocalStoreKeys() {
		let accountId = this.currentAccount.id;
		let userId = this.currentUser.userId;

		let qpKey = loc(LIST_QP_LOCAL_STORE_KEY, [accountId, userId]);
		set(this, 'qpLocalStoreKey', qpKey);

		let colCustKey = loc(LIST_COL_CUST_LOCAL_STORE_KEY, [accountId, userId]);
		set(this, 'colCustLocalStoreKey', colCustKey);
	}

	_updateColsToLocalStore(columnsVisibilityState) {
		let localStoreKey = this.colCustLocalStoreKey;
		set(this, `localStore.${localStoreKey}`, columnsVisibilityState);
	}

	@action
	toggleSidebar() {
		this.toggleProperty('isSideBarEnabled');
	}

	@action
	routeToSelfWithParams(queryParams) {
		this.transitionToRoute('alerts.index', { queryParams });
	}

	@action
	routeToSelfWithFilterParams(queryParams){
		this.transitionToRoute('alerts.index', { queryParams: { ...queryParams, page: 1 } });
	}

	@action
	resetFilter() {
		if(this.isSideBarEnabled)
			this.toggleSidebar();
		set(this, 'filter', null); // retains other query params (dir, sort_by, page)
		let queryParams = {
			dir: this.dir,
			filter: this.filter,
			page: 1,
			sort_by: this.sort_by,
		};
		 
		this.router.transitionTo('alerts.index', { queryParams });
	}

	/**
	 * Resets all query params to defaults
	 */
	@action
	resetQPToDefaults() {
		this.setProperties({
			dir: this.defaults.dir,
			filter: this.defaults.filter,
			page: this.defaults.page,
			sort_by: this.defaults.sort_by
		});
	}

	@action
	setColumns(columnsVisibilityState) {
		this._updateColsToLocalStore(columnsVisibilityState);
		this.send('refreshModel');
	}
}

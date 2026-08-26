import Controller from '@ember/controller';
import { set, setProperties } from '@ember/object';
import { storageFor } from "ember-local-storage";
import { loc } from "@ember/string";
import { LIST_QP_LOCAL_STORE_KEY } from "freshservice/constants/filter-fields-options";
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default  class IndexController extends Controller {
	queryParams =  ['dir', 'filter', 'sort_by', 'page'];

	@service currentAccount;
	@service currentUser;
	
    @storageFor("purchase-orders") localStore;

    @tracked page= 1;
	@tracked dir = null;
	@tracked filter= null;
	@tracked sort_by= null;
	@tracked isSideBarEnabled= false;
	@tracked qpLocalStoreKey;

	constructor() {
        super(...arguments);
		this._setLocalStoreKeys();
		this._prePopulateParams();
	}

	_setLocalStoreKeys() {
		let accountId = this.currentAccount.id;
		let userId = this.currentUser.userId;

		let qpKey = loc(LIST_QP_LOCAL_STORE_KEY, [accountId, userId]);
		// set(this, "qpLocalStoreKey", qpKey);
		this.qpLocalStoreKey = qpKey;
	}
	_prePopulateParams() {
		let qpKey = this.qpLocalStoreKey;
		let {
			isSideBarEnabled  =  this.isSideBarEnabled
		} = this.localStore.get(qpKey) || {};
		
		this.isSideBarEnabled = isSideBarEnabled;
	}

	@action
	toggleSidebar(toggleVal) {
		if(toggleVal !== undefined) {
			set(this, 'isSideBarEnabled', toggleVal)
			this.isSideBarEnabled = toggleVal;
		}
		else {
			this.isSideBarEnabled = !this.isSideBarEnabled;
		}

		let qpKey = this.qpLocalStoreKey;
		let localStoreData = this.localStore.get(qpKey);
		localStoreData["isSideBarEnabled"] = this.isSideBarEnabled;
		set(this,`localStore.${qpKey}`, localStoreData);
	}
	@action
	routeToSelfWithParams(queryParams) {
		this.transitionToRoute("purchase_orders", { queryParams });
	}

	@action
	applyFilter(queryParams) {
		this.transitionToRoute("purchase_orders", { queryParams });
		this.send('resetPageScroll');
	}

	@action
	resetFilter(queryParams) {
		this.filter = null;
		this.transitionToRoute("purchase_orders", { queryParams });
	}

	@action
	refresh() {
		return this.send('refreshPage');
	}

	@action
	setPage(page) {
		this.page = page;
	}

	@action
	resetQPToDefaults() {
		setProperties(this,{
			dir: this.dir,
			filter: this.filter,
			page: this.page,
			sort_by: this.sort_by
		});
	}
	@action
	setFilter(filter) {
        this.filter = filter;
	}

}

import Controller from '@ember/controller';
import { set, action } from '@ember/object';
import { inject as service } from '@ember/service';
import { storageFor } from "ember-local-storage";

export default class IndexController extends Controller {
	@service router;
	@service currentAccount;
	@service currentUser;
	@storageFor("sam") localStore;

	queryParams = ['dir', 'sort_by', 'filter', 'page', 'search', 'view'];
	page = 1;
	dir = 'asc';
	sort_by = null;
	filter = null;
	search = null;
	view = null;

	isSideBarEnabled = false;
	tempCategoryOption = null;

	init() {
		this.tempCategoryOption = this.store.createRecord('application-category', {
			name: 'temp'
		});

		super.init(...arguments);
		this._setLocalStoreKeys();

		let qpKey = this.qpLocalStoreKey;
		let {
			isSideBarEnabled  =  this.isSideBarEnabled
		} = this.localStore.get(qpKey) || {};

		set(this, 'isSideBarEnabled', isSideBarEnabled);
	}

	_setLocalStoreKeys() {
		let accountId = this.currentAccount.id;
		let userId = this.currentUser.userId;

		let qpKey = `qp:${accountId}:${userId}`;
		set(this, "qpLocalStoreKey", qpKey);
	}

	@action
	pageTransition(params) {
		this.send('prevNextpage', params);
	}

	@action
	sortTransition(params) {
		this.send('sortingPage', params);
	}

	@action
	toggleSidebar(toggleVal) {
		if(toggleVal !== undefined) {
			set(this, 'isSideBarEnabled', toggleVal)
		}
		else {
			this.toggleProperty("isSideBarEnabled");
		}

		//TODO: Should not combine this 'isSideBarEnabled' property with the Queryparam object.
		// Move this property as seprate storage key.
		let qpKey = this.qpLocalStoreKey;
		let localStoreData = this.localStore.get(qpKey);
		localStoreData["isSideBarEnabled"] = this.isSideBarEnabled;
		this.set(`localStore.${qpKey}`, localStoreData);
	}

	@action
	applyFilter(queryParams) {
		this.transitionToRoute("sam", { queryParams });
		this.send('resetPageScroll');
	}

	@action
	resetFilter(queryParams) {
		set(this, "filter", null);
		this.transitionToRoute("sam", { queryParams });
	}

	@action
	refresh() {
		return this.send('refreshPage');
	}
}

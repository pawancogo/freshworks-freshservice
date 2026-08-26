import Route from '@ember/routing/route';
import { storageFor } from "ember-local-storage";
import { tracked } from '@glimmer/tracking';
import { set, action } from '@ember/object';
import { inject as service } from '@ember/service';
import { USER_VIEW_USAGE_PERCENTAGE, DEFAULT_SAAS_PARAMS } from 'freshservice/constants/sam/sam-constants';


const DEFAULT_PARAMS = {
	page: 1,
	per_page: 20,
	view_name: 'all'
}

export default class UserRoute extends Route {
	@service currentAccount;
	@service currentUser;
	@service router;
	@storageFor('sam-users') localStore;
	@tracked isSideBarEnabled = false;

	get queryParams() {
		const params = {
			dir: {
				refreshModel: true
			},
			order_type: {
				refreshModel: true
			},
			order_by: {
				refreshModel: true
			},
			search_term: {
				refreshModel: true
			},
			page: {
				refreshModel: true
			},
			per_page: {
				refreshModel: true
			},
			view_name: {
				refreshModel: true
			},
			view_override: {
				refreshModel: false
			},
		};
		params.filter = {
			refreshModel: true
		};
		return params;
	}

	setupController(controller, model) {
		super.setupController(controller, model);
		this.controllerFor('sam.show').setProperties({
			toggleSidebar: this.toggleSidebar,
			refreshUsersModel: this.refreshUsersModel,
			isSideBarEnabled: this.isSideBarEnabled,
		});
		this.prePopulateParams();
	}

	beforeModel(transition) {
		let queryParams = transition.to.queryParams;
		let userViewName = queryParams.view_name;
		if (!userViewName) {
			let samId = this.paramsFor('sam.show').sam_id;
			let samObject = this.store.peekRecord('sam', samId);
			if(samObject.applicationType === 'saas'){
				queryParams = Object.assign(queryParams, DEFAULT_SAAS_PARAMS);
			} else {
				queryParams = Object.assign(queryParams, DEFAULT_PARAMS);
			}
			this.transitionTo({ queryParams: queryParams });
		}
	}

	model(params) {
		let viewName = params.view_name;
		let samId = this.paramsFor('sam.show').sam_id;
		params.id = samId;
		delete params.view_override
		// updating view_name params based
		params.view_name = USER_VIEW_USAGE_PERCENTAGE[params.view_name] ? 'all' : params.view_name;
		// deleting the search_term query param, if it's not present/null or backend validations will fail
		if (!params.search_term)
			delete params.search_term
		this.store.query('application-user', params, {
			reload: true
		}).then(userRes => {
			this.controllerFor('sam.show').setProperties({
				userListRes: userRes,
				fetchedUserData: true,
				userViewName: viewName
			});
			return userRes;
		});
	}

	get qpLocalStoreKey() {
		let accountId = this.currentAccount.id;
		let userId = this.currentUser.userId;
		return `qp:${accountId}:${userId}`;
	}

	prePopulateParams() {
		let {
			isSideBarEnabled  =  this.isSideBarEnabled
		} = this.localStore.get(this.qpLocalStoreKey) || {};

		this.isSideBarEnabled = isSideBarEnabled;
		this.controllerFor('sam.show').set('isSideBarEnabled', this.isSideBarEnabled);
	}

	@action
	refreshUsersModel() {
		return this.refresh();
	}

	@action
	toggleSidebar(toggleVal) {
		this.isSideBarEnabled = toggleVal ? toggleVal : !this.isSideBarEnabled;
		let localStoreData = this.localStore.get(this.qpLocalStoreKey) || {};
		localStoreData.isSideBarEnabled = this.isSideBarEnabled;
		set(this,`localStore.${this.qpLocalStoreKey}`, localStoreData);
		this.controllerFor('sam.show').set('isSideBarEnabled', this.isSideBarEnabled);
	}
}

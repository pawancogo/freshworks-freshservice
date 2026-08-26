import Route from '@ember/routing/route';
import { A } from '@ember/array';
import { action } from '@ember/object';
import { storageFor } from 'ember-local-storage';
import { inject as service } from '@ember/service';
import { jsonStringify } from 'freshservice/utils/common';
import { task } from 'ember-concurrency';
import { isDefaultFilter, getDefaultFilter } from 'freshservice/constants/sam/list-filter';
import { DISCOVERED } from 'freshservice/constants/sam/sam-constants';
import CustomField from 'freshservice/models/fragments/sam/custom-field';
import defineCustomModel from 'freshservice/utils/define-custom-model';
import {
	ENTITY_TYPE,
	ENTITY_URL,
} from 'freshservice/constants/relationship-map';
import Ember from 'ember';

const PER_PAGE = 50;
const POLL_TIME = 60 * 1000;

export default class IndexRoute extends Route {
	@service store;
	@service currentAccount;
	@service simplePoll;

	@storageFor('sam') localStore;

	pollInstance = null;

	queryParams = {
		dir: {
			refreshModel: true
		},
		sort_by: {
			refreshModel: true
		},
		filter: {
			refreshModel: true,
			scope: 'controller'
		},
		page: {
			refreshModel: true
		},
		search: {
			refreshModel: true
		},
		view: {
			refreshModel: true
		}
	};

	params = null;

	beforeModel(transition) {
		/**
		 * Check incoming query params and
		 * pick last saved from localStorage, if not present
		 */
		let queryParams = transition.to.queryParams;

		if (Object.keys(queryParams).length === 0) {
			let localStoreParams = this._getLocalStoreParams();
			localStoreParams.search = null;

			let hasLocalStoreParams = A(Object.values(localStoreParams)).compact().length > 0;

			if (hasLocalStoreParams) {
				// transition.abort();
				this.transitionTo("sam.index", { queryParams: localStoreParams });
				this._updateLocalStore({});
			}
		}
	}

	model(params) {

		let queryParams = this._serializeParams(params);
		this._updateLocalStore(queryParams);
		this.set('params', queryParams);

		return defineCustomModel({
			fieldsModelName: 'application-field',
			customModel: CustomField
		}, this.store);
	}

	setupController(controller) {
		super.setupController(controller, {});

		controller.set('loadModelData', this.loadModelData);

		// Filter params is set to null in resetfilter, after every reset default filter should be set.
		if (controller.get('filter') === null) {
			controller.set('filter', jsonStringify(getDefaultFilter(this.currentAccount)));
		}
		this.loadModelData.perform(controller);
	}

	loadSoftwareDirectoryDetails(sams) {
		let loadedSoftwareIds = sams.store
			.peekAll('software')
			.map(a => parseInt(a.id));

		let payload = {
			'directory_ref_ids[]': sams
				.mapBy('directoryRefId')
				.compact()
				.filter(n => !loadedSoftwareIds.includes(n))
		};

		if (payload['directory_ref_ids[]'].length > 0) {
			return this.store.query('software', payload)
		}
	}

	loadSoftwareStatuses(sams) {
		sams.content.forEach((software) => software && this.store.find('application-sync-status', +software.id));
	}

	@(task(function* (controller) {
		let sams;
		let { order_type, filter, page, order_by, per_page, search_term } = this.params;
		let discovered_view = this.params.view === DISCOVERED;
		let params = { order_type, filter, page, order_by, per_page, search_term,discovered_view };

		yield this.store
			.query('sam', params)
			.then(results => {
				sams = results;
				controller.set('sams', sams);
			});

		// Feature Flag for SaaS, Fetching directory items only when flag is enabled
		if (this.currentAccount.hasAnyFeature('saas_app_management', 'saas_app_management_trial')) {
			yield this.loadSoftwareDirectoryDetails(sams);

			if (this.pollInstance) this.simplePoll.stopPolling(this.pollInstance);
			this.pollInstance = this.simplePoll.startPolling(
				() => {
					if (!Ember.testing && `${location.pathname}/` !== ENTITY_URL[ENTITY_TYPE.SOFTWARE]) {
						if (this.pollInstance) this.simplePoll.stopPolling(this.pollInstance);
						return;
					}
					this.loadSoftwareStatuses(sams);
				},
				POLL_TIME, null);
		}
	})) loadModelData

	resetController(controller, isExiting) {
		if (isExiting) {
			// isExiting would be false if only the route's model was changing
			controller.setProperties({
				search: null
			});
		}
	}

	_getLocalStoreParams() {
		let qpKey = this.controllerFor("sam.index").get("qpLocalStoreKey");
		let { dir, filter, page, sort_by, view } = this.localStore.get(qpKey) || {};

		return { dir, filter, page, sort_by, view };
	}

	_serializeParams(params) {
		let object = {};
		object.per_page = PER_PAGE;
		object.page = params.page;
		object.order_type = params.dir ? params.dir : 'asc';
		object.view = params.view;
		object.filter = (params.filter && !isDefaultFilter(params.filter, this.currentAccount)) ? params.filter : jsonStringify(getDefaultFilter(this.currentAccount));

		if (params.sort_by) {
			object.order_by = params.sort_by;
		}
		if (params.search) {
			object.search_term = params.search;
		}

		return object;
	}

	_updateLocalStore(queryParams) {
		let localStoreKey = this.controllerFor('sam.index').get('qpLocalStoreKey');
		let existingLocalStore = this.localStore.get(localStoreKey);

		// TODO: Should not combine this 'isSideBarEnabled' property with the Queryparam object.
		// Move this property as seprate storage key.
		let isSideBarEnabled = existingLocalStore ? existingLocalStore.isSideBarEnabled : false;

		let { order_type, filter, page, order_by, view } = queryParams;
		this.set(`localStore.${localStoreKey}`, { dir: order_type, filter , page, sort_by: order_by, isSideBarEnabled, view });
	}

	@action
	resetPageScroll() {
		window.scrollTo(0, 0);
	}

	@action
	prevNextpage(params) {
		this.transitionTo('sam.index', params);
		this.resetPageScroll();
	}

	@action
	sortingPage(params) {
		this.transitionTo('sam.index', params);
	}

	@action
	refreshPage() {
		return this.refresh();
	}

	@action
	didTransition() {
		if(this.pollInstance) this.simplePoll.stopPolling(this.pollInstance);
		return true;
	}

	@action
	deactivate() {
		if(this.pollInstance) this.simplePoll.stopPolling(this.pollInstance);
	}
}

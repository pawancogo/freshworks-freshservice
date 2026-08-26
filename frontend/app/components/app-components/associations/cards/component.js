import Component from '@glimmer/component';

import { A } from '@ember/array';
import { assert } from '@ember/debug';
import { action } from '@ember/object';
import { later } from '@ember/runloop';
import { reads } from 'macro-decorators';
import { isPresent } from '@ember/utils';
import { task } from 'ember-concurrency';
import { underscore } from '@ember/string';
import { tracked } from '@glimmer/tracking';
import { pluralize } from 'ember-inflector';
import { inject as service } from '@ember/service';

import objectToQueryString from 'freshservice/utils/json-to-querystring';

export default class AppComponentsAssociationsCards extends Component {
	@service store;
	@service fetch;
	@service infinity;
	@service entityAssociations;

	@tracked showDetachModal = false;
	@tracked hasClickLoadMore = false;
	@tracked associatedItems = A([]);
	@tracked currentPage = 1;

	moduleName = this.args.config.moduleName;
	subModuleName = this.args.config.subModuleName;
	subModuleType = this.args.config.subModuleType;
	queryParams = this.args.config.queryParams;

	@reads('fetchAssociatedItems.isRunning') isRunning;
	@reads('fetchAssociatedItems.lastSuccessful.value') fetchedItems;

	constructor() {
		super(...arguments);
		this.attestParams();
		this.fetchAssociatedItems.perform().then(() => {
			this.args?.associationCollection?.(this.subModuleName, this.subModuleType, this.fetchedItems);
		});
	}

	attestParams() {
		assert(
			'model is required to run few actions',
			isPresent(this.args.model)
		);

		assert(
			'Config data is required to render the associated items',
			isPresent(this.args.config)
		);

		assert(
			'Detach callback is required which can be used by parent component to perform actions for detach the item from the parent Model',
			isPresent(this.args.detachCallBack)
		);
	}

	get entityAssociationsForModule() {
		return this.entityAssociations[`${this.moduleName}AssociatedList`];
	}

	@(task(function* (loadMore = false) {
		let subModuleNameUrl = this.args.config?.subModuleNameUrl || pluralize(this.subModuleName);
		let url = `${pluralize(this.moduleName)}/${this.args.model.id}/${subModuleNameUrl}`;

		if (this.queryParams) {
			let params = objectToQueryString(this.queryParams);
			url = url.includes('?') ? `${url}&${params}` : `${url}?${params}`;
		}

		let associatedItems = yield this.fetch.request(url, { method: 'GET' }).catch(() => {
			this.isAssociationEmpty(this.subModuleName, this.subModuleType, true);
		});

		let targetName = underscore(pluralize(this.subModuleName));

		if (associatedItems && associatedItems[targetName]?.length) {
			if(this.args.config?.processData) this.args.config.processData(associatedItems);
			this.store.pushPayload(associatedItems);

			this.hasClickLoadMore = associatedItems?.meta?.has_next || associatedItems?.meta?.total_pages > this.currentPage;
			// if any one of the entity has load more, do not show empty state
			this.args?.updateHasLoadMore(this.subModuleName, this.hasClickLoadMore);

			let items = associatedItems[targetName].map((data) => {
				return this.store.peekRecord(this.subModuleName, data.id);
			});

			// when performing view more action there is possibility of getting the same data in the next
			// page which is already associated in the UI, to avoid that we filter which are already present
			if(this.args.config.multiple) {
				const currentSubModuleAssociations = this.entityAssociationsForModule[this.subModuleType || this.subModuleName];
				if(currentSubModuleAssociations?.length) {
					items = items.filter(item => (!currentSubModuleAssociations.includes(item)));
				}
			}

			this.associatedItems.pushObjects(items);

			if (loadMore) {
				later(() => {
					let element = document.querySelector(`.association-card-${items[0].id} .delete--btn`);
					element?.focus();
				}, 100);
			}

			this.isAssociationEmpty(this.subModuleName, this.subModuleType, false);
			return this.associatedItems;
		}

		// conveys to parent component if associations are empty.
		this.isAssociationEmpty(this.subModuleName, this.subModuleType, true);
		return this.associatedItems;
	}).drop()) fetchAssociatedItems;

	@action
	onClickAssociateDelete(item) {
		item.reload().then((data) => {
			this.showDetachModal = data;
		});
	}

	@action
	detachAssociatedItem(model, config) {
		this.args?.detachCallBack?.(model, this.fetchedItems, config);
		this.showDetachModal = null;
	}

	@action
	loadMoreItems() {
		if(this.queryParams.page) {
			this.queryParams.page = this.currentPage + 1;
			this.currentPage = this.queryParams.page;
		} else if(this.args.config.multiple) {
			const currentSubModuleAssociations = this.entityAssociationsForModule[this.subModuleType || this.subModuleName];
			if(currentSubModuleAssociations.length) {
				this.queryParams.offset = currentSubModuleAssociations.length;
			}
		}
		this.hasClickLoadMore = false;
		this.fetchAssociatedItems.perform(true);
	}

	@action
	isAssociationEmpty(modelName, subModelName = null, value) {
		this.args?.isCardEmpty?.(modelName, subModelName, value);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		// resetting of service is required so that when transitioned from other page to associations
		// it loads from intial state, otherwise it will hide entities which are already loaded.
		this.entityAssociations[`${this.moduleName}AssociatedList`] = {};
	}
}
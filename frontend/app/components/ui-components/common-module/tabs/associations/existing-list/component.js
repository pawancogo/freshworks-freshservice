import Component from '@glimmer/component';

import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { tracked } from '@glimmer/tracking';
import { pluralize } from 'ember-inflector';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { action, set, setProperties, computed } from '@ember/object';

import InfinityModel from 'ember-infinity/lib/infinity-model';
import allyUtils from 'freshservice/utils/ally-utils';

const DEBOUNSE_MS = 350;
const SEARCH_TERM_MIN_LENGTH = 2;

export default class ExistingFormComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service announcer;
	@service infinity;
	@service workspaces;
	@service flashMessages;
	@service currentAccount;
	@service entityAssociations;

  @tracked subModuleModel = null;
	@tracked searchEnabled = false;
	@tracked searchTerm = null;
	@tracked searchText = "";
	@tracked searchItems = null;
	@tracked isAssociateBtnDisabled = true;
	@tracked parentModelId = this.args.parentModel.id;
	@tracked moduleName = this.args.config.moduleName;
	@tracked subModuleName = this.args.config.subModuleName;
	@tracked subModuleType = this.args.config?.subModuleType
	@tracked selectedList = A([]);
	@tracked isAllSelected = false;
	@tracked showMoreSelectedList = false;

	constructor() {
		super(...arguments);
		this.fetchExistingItems.perform();
	}

	@computed('selectedList.@each')
	get selectAllState() {
		return { 
			value: this.selectedList.length === 30, 
			indeterminate: this.selectedList.length >= 1 && this.selectedList.length < 30 
		};
	}

	get isAssociating() {
		return this.linkExistingAssociate.isRunning;
	}

	get extendedInfinityModel() {
		return InfinityModel.extend({
			canLoadMore: true,
			afterInfinityModel(data) {
				this.canLoadMore = data?.meta?.has_next;
			}
		});
	}

	get existingItems() {
		return this.searchEnabled ? this.searchItems : this.loadedExistingItems;
	}

	get loadedExistingItems() {
		return this.fetchExistingItems?.lastSuccessful?.value;
	}

	get urlEndpoint() {
		if(this.args.config.multiple) {
			if(this.args.config?.associateConfig?.url) return this.args.config?.associateConfig?.url;
			// entity/:id/sub_entity
			return `${pluralize(this.moduleName)}/${this.parentModelId}/${pluralize(this.subModuleName)}`;
		} else {
			return `${pluralize(this.moduleName)}/${this.parentModelId}/${pluralize(this.subModuleName)}/${this.subModuleModel.id}`;
		}
	}

	get searchUrlEndpoint() {
		return this.args.config?.searchConfig?.url || `${pluralize(this.subModuleName)}/search?q=`;
	}

	get showSelectAll() {
		return this.args.config.multiple && this.existingItems?.length && !this.args.config.hideSelectAll
	}

	@(task(function* () {
		let params = { per_page: 30 }

		this.selectedList = A([]);

		params = { ...params, ...this.args.config?.subModuleConfig?.list };

		try {
			let results = yield this.infinity.model(this.subModuleName, params, this.extendedInfinityModel);
			return results;
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchExistingItems;

	@(task(function*() {
		// disable when performing a search for single select
		if (!this.args.config.multiple) this.isAssociateBtnDisabled = true;

		yield timeout(DEBOUNSE_MS);
		const term = this.searchText;

		if (term.length < SEARCH_TERM_MIN_LENGTH) {
			this.searchEnabled = false;
			this.searchTerm = null;
			return;
		}

		this.searchItems = [];
		this.searchEnabled = true;
		this.searchTerm = term;

		try {
			let results = yield this.fetch.request(`${this.searchUrlEndpoint}${term}`, { method: 'GET' });
			// there will be always one key only for the api response
			let key = Object.keys(results)[0];
			if(this.args.config?.processData) {
				this.args.config.processData(results);
			}

			let type = this.subModuleType ? this.subModuleType : this.subModuleName;
			let entities = this.entityAssociations[`${this.moduleName}AssociatedList`];
			if(entities[type]?.length) {
				entities = A(entities[type]).mapBy('id');
				results[key] = results[key].filter(entity => !entities.includes(String(entity.id)));
			}

			this.store.pushPayload(results);
			// search has no pagination, so it is always 30 items
			results = results[key];
			let resultsIds = results.map(entity => String(entity.id));
			this.searchItems = this.store.peekAll(this.subModuleName).filter(entity => resultsIds.includes(entity.id));
			const translationPath = allyUtils.searchResultTranslationPath(this.searchItems.length);
			this.announcer.a(this.intl.t(translationPath, { count: this.searchItems.length }), { delay: 1000 });
		} catch (e) {
			if(e?.errors[0]?.code === 'invalid_field') {
				this.flashMessages.danger(e.errors[0].message);
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		}
	}).restartable()) fetchItemOnSearch;

	@action
	resetAssociationsSearch(e) {
		e.preventDefault();
		e.stopPropagation();
		this.searchText = "";
		this.searchEnabled = false;
		this.searchTerm = null;
		this.searchItems = null;
		// Also clear the input field value
		const searchInput = document.querySelector('[data-test-id="test-existing-search-bar"]');
		if (searchInput) {
			searchInput.value = '';
		}
	}

	@action
	selectAllRows() {
		this.resetSelectedList();

		this.isAllSelected = !this.isAllSelected;

		if (this.isAllSelected) {
			this.existingItems.forEach((item, index) => {
				// select first 30 objects
				if(index < 30) {
					this.selectedList.pushObject(item);
					item.set('selected', true);
				} else {
					item.set('selected', false);
					item.set('disabled', true);
				}
			});
		}

		this.isAssociateBtnDisabled = this.selectedList.length ? false : true;

		run.next(() => {
			let input = document.querySelector('.search-section .ui-component-check-box input');
			input && input.focus();
		});
	}

	@action
	entityUrl(entity, subModuleName) {
		return this.args.config?.entityUrl(entity, subModuleName);
	}

	@action
	loadMore(config) {
		config.canLoadMore && this.infinity.infinityLoad(config);
	}

	@action
	linkAssociate(item) {
		this.subModuleModel = item;
		this.isAssociateBtnDisabled = false;
	}

	@action
	selectRow(item, e) {
		let parent = e?.target?.parentElement;

		if (item.selected) {
			this.selectedList.removeObject(item);
			set(item, 'selected', false);
			this.existingItems.forEach(item => {
				if(!item.selected) {
					set(item, 'disabled', false);
				}
			});
		} else {
			this.selectedList.pushObject(item);
			set(item, 'selected', true);
			if(this.selectedList.length === 30) {
				this.existingItems.forEach(item => {
					if(!item.selected) {
						set(item, 'disabled', true);
					}
				});
			}
		}

		this.isAssociateBtnDisabled = this.selectedList.length ? false : true;

		run.next(() => {
			parent.querySelector('input')?.focus();
		});
	}

	@(task(function*() {
		let body = { type: 'link' };
		let config = this.args.config?.associateConfig;

		if (this.args.handleCustomAssociation) {
			this.args.handleCustomAssociation(this.subModuleModel, true);
			return;
		}

		if (this.args.config.multiple && config) {
			// alwawys use integer value
			body = { [config.key]: this.selectedList.getEach(config.value).map(id => +id), ...config?.body || {} };
			
			if(config.module_type) body['module_type'] = config.module_type

			yield this.fetch.request(this.urlEndpoint, { method: config?.method || 'PUT', body }).then((data) => {
				this.isAssociateBtnDisabled = true;

				if(this.args.config?.processData) {
					this.args.config.processData(data);
				}
				this.store.pushPayload(data);

				this.args.linkAssociateItem?.(this.subModuleType || this.subModuleName, this.selectedList);

				let moduleName = this.selectedList.length > 1 ? pluralize(this.subModuleName) : this.subModuleName;
				this.flashMessages.success(this.intl.t(`fs.common.modules.associations.link_message_${moduleName}`));

				this.resetSelectedList();

			}).catch((e) => this.errorMessage(e));
		} else {
			body = { ...body, ...this.args.config.associateConfig?.body || {} };

			yield this.fetch.request(this.urlEndpoint, { method: 'PUT', body }).then((data) => {
				this.isAssociateBtnDisabled = true;

				if (!this.subModuleModel.constructor.modelName) {
					this.store.pushPayload({ [this.subModuleName]: this.subModuleModel });
					this.subModuleModel = this.store.peekRecord(this.subModuleName, this.subModuleModel.id);
				} else {
					this.store.pushPayload(data);
				}

				this.args.linkAssociateItem?.(this.subModuleType || this.subModuleName, this.subModuleModel);

				this.flashMessages.success(this.intl.t(`fs.common.modules.associations.link_message_${this.subModuleName}`));

			}).catch((e) => this.errorMessage(e));
		}
	}).restartable()) linkExistingAssociate;

	errorMessage(error) {
		if (error.errors && (error.errors[0].code === 'invalid_value')) {
			this.flashMessages.danger(error.errors[0].message);
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	resetSelectedList() {
		// intermittent issue when existing list contains previous selected items
		if(this.selectedList.length) {
			this.existingItems.forEach(item => {
				setProperties(item, {
					selected: false,
					disabled: false
				});
			});
			if (this.searchEnabled) {
				this.loadedExistingItems.forEach(item => {
					setProperties(item, {
						selected: false,
						disabled: false
					});
				});
			}
			this.selectedList = A([]);
		}
	}

	get displaySelectedList() {
		if (this.showMoreSelectedList) return this.selectedList;
		return this.selectedList.slice(0, 10);
	}

	get listRemainingCount() {
		return this.selectedList.length - this.displaySelectedList.length;
	}

	@action
	cancelExistingList() {
		this.args?.cancelCallback?.();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.resetSelectedList();
		this.subModuleModel = null;
		this.searchItems = null;
		this.searchTerm = null;
		this.isAssociateBtnDisabled = false;
	}
}
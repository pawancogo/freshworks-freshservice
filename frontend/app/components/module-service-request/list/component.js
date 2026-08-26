import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import allyUtils from 'freshservice/utils/ally-utils';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';

const MIN_SEARCH_KEYWORD_LENGTH = 2;

export default class ModuleServiceRequestCatalogListComponent extends Component {
	@service store;
	@service infinity;
	@service announcer;
	@service intl;
	@service currentAccount;

	@tracked items = [];
	@tracked otherCategoryResults = null;
	@tracked categoryId = null;
	@tracked search = null;
	@tracked categories	= [];

	sliderView = this.args.sliderView;
	isAddItemRequest	=	this.args.isAddItemRequest;
	isAddChildSRRequest	=	this.args.isAddChildSRRequest;
	filterParams;

	get isAllItems() {
		return this.categoryId === null;
	}

	get showMostPopular() {
		return !this.sliderView && this.isAllItems && !this.showSearch;
	}

	get showSearch() {
		return this.isMinimumLength(this.search);
	}

	get shouldFetchOtherCategoryResults() {
		return this.items && !this.items.length && this.showSearch && !this.isAllItems;
	}

	get showOtherCategoryResults() {
		return this.shouldFetchOtherCategoryResults && this.otherCategoryResults?.length;
	}

	get isDataLoading() {
		return this.fetchItems.isRunning || this.fetchPopularItems.isRunning || this.areCategoriesLoading;
	}

	get isCategoryHierarchyAllowed() {
		return this.currentAccount.hasTempFeature('itsm_category_hierarchy');
	}

	get currentCategoryName() {
		//this.items.meta.category_name is required because sub hierarchy level category name needs to shown in empty page if there is no service items when we refresh
		//It won't be fetched because it is not the root level category
		const categoryName = (this.categoryId && this.store.peekRecord('service-category', this.categoryId)?.name) || this.items?.meta?.category_name;
		return this.isAllItems ? this.intl.t('fs.request_items.catalog_list.all_items') : unEscapeSpecialChars(categoryName);
	}

	get isInitDataLoading() {
		return (this.fetchItems.performCount === 1) && this.fetchItems.isRunning;
	}

	get areCategoriesLoading() {
		return this.fetchCategories.isRunning;
	}

	get showFullPageEmptyState() {
		return !this.areCategoriesLoading && !this.categories.length;
	}

	constructor() {
		super(...arguments);

		if(!this.sliderView) {
			this.categoryId = this.args.category;
			this.search = this.args.search;
			this.fetchPopularItems.perform();
		}

		this.fetchCategories.perform();
		this.fetchItems.perform();
	}

	@(task(function*(callback) {
		let filterParams = this.addAdditionalFilters();

		//We need to fetch the categories of parent level only in list page, not in slider view
		if(this.isCategoryHierarchyAllowed && !this.sliderView) {
			filterParams.category_hierarchy = 'true';
		}
		this.categories = yield this.store.query('service-category', filterParams).catch(() => null);
		if (typeof callback === 'function') { callback(); }
	}).restartable()) fetchCategories;

	@(task(function*() {
		this.mostPopularItems = yield this.store.query('service-item', this.mostPopularItemsFilterParams()).catch(() => null);
	}).restartable()) fetchPopularItems;

	isMinimumLength(keyword) {
		return keyword?.trim().length >= MIN_SEARCH_KEYWORD_LENGTH;
	}

	@(task(function*() {
		this.filterParams = { perPage: 30, aurora_search: true };

		this.categoryId ? this.filterParams.category_id = this.categoryId : null;
		this.showSearch ? this.filterParams.search_term = this.search : null;

		this.filterParams = this.addAdditionalFilters(this.filterParams);

		this.items = yield this.infinity.model('service-item', this.filterParams).catch((errClass) => {
			if(errClass.errors?.find(er => er.detail.field === 'category_id')) {
				this.args.clearRouteCategory();
			}
		});

		const translationPath = allyUtils.searchResultTranslationPath(this.items.length);
		this.announcer.a(this.intl.t(translationPath, { count: this.items.length }), { delay: 1000 });

		this.shouldFetchOtherCategoryResults && this.searchFromOtherCategories.perform();

	}).restartable()) fetchItems;

	@(task(function*() {
		let filterParams = { perPage: 30, search_term: this.search };
		filterParams = this.addAdditionalFilters(filterParams);

		this.otherCategoryResults = yield this.infinity.model('service-item', filterParams).catch(() => null);
	}).restartable()) searchFromOtherCategories;

	updateItemsContainer() {
		this.otherCategoryResults = null;
		this.fetchItems.perform();
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	@action
	workspaceFilterUpdated(callback) {
		this.fetchCategories.perform(callback);
		this.updateItemsContainer();
	}

	@action
	categoryOrSearchUpdatedInRoute() {
		this.categoryId = this.args.category;
		this.search = this.args.search;

		this.updateItemsContainer();
	}

	@action
	categoryChangedInDD(category, dropdown) {
		this.categoryId = category.id;
		this.updateItemsContainer();
		dropdown.actions.close();
	}

	@action
	searchItems(searchText) {
		if(!(this.filterParams.search_term || this.isMinimumLength(searchText)) ||
			this.filterParams.search_term?.trim() === searchText?.trim()) {
			return;
		}

		this.updateSearchTerm(searchText);

		if(this.sliderView) {
			this.updateItemsContainer();
		}
	}

	updateSearchTerm(searchTerm) {
		if(this.sliderView) {
			this.search = searchTerm;
		} else {
			this.args.updateRouteSearchTerm(searchTerm);
		}
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	addAdditionalFilters(filterParams = {}) {
		if (this.isAddItemRequest) {
			filterParams.filter = this.args.shouldShowLoanerItems ? 'non_bundle' : 'permanent_non_bundle';
		}

		if(this.isAddChildSRRequest) {
			filterParams.filter = 'non_create_child';
		}
		if(this.args.selectedWorkspaceId) {
			filterParams.workspace_id = this.args.selectedWorkspaceId;
		}

		return filterParams;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	mostPopularItemsFilterParams() {
		return { filter: 'frequently_requested' };
	}

	@action
	clearSearch() {
		if(this.sliderView) {
			this.search = null;
		} else {
			this.updateSearchTerm();
		}

		document.getElementById('search-catalog-items').focus();
		this.updateItemsContainer();
	}
}

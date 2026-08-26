import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action, set } from '@ember/object';
import { A } from '@ember/array';
import { run } from '@ember/runloop';

import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

const CHILD_ITEM_PERPAGE_LIMIT = 30;
const MIN_SEARCH_TERM_LENGTH = 2;

export default class AdditionalItemsComponent extends Component {

	@service store;
	@service srForm;
	@service router;

	item = this.args.item;
	serviceRequest = this.args.serviceRequest;

	@tracked nextPageCount;
	@tracked nextPage = 1;
	@tracked searchNextPageCount;
	@tracked searchNextPage = 1;
	@tracked showSearchResults = false;
	@tracked showSearchBox = false;
	@tracked searchResults = A([]);
	@tracked selectedItems = A([]);
	@tracked showToggleSelectedItems = false;
	@tracked selectedItemIds = [];

	get showErrorMessage() {
		return this.args.showErrorMessage;
	}

	get selectedItemsList() {
		if(this.showToggleSelectedItems && !this.showErrorMessage) {
			return this.selectedItems.slice(0,3);
		}
		return this.selectedItems;
	}

	get showDefaultChildItems() {
		return this.item.childItems.length && !this.showSearchResults && !this.searchAdditionalItems.isRunning;
	}

	get showDefaultMoreItemsLink() {
		return this.nextPageCount && !this.showSearchResults;
	}

	get showSearchMoreItemsLink() {
		return this.searchNextPageCount && this.showSearchResults;
	}

	get showLoader() {
		return this.getAdditionalItems.isRunning || this.searchAdditionalItems.isRunning;
	}

	get showNoResults() {
		return (this.searchResults.length === 0) && !this.searchAdditionalItems.isRunning;
	}

	get defaultItemsList() {
		if(!this.selectedItems.length)
			return this.item.childItems;

		return this.item.childItems.filter(item => !this.selectedItemIds.includes(item.id));
	}

	constructor() {
		super(...arguments);
		this.getAdditionalItems.perform();
	}

	getSelectedItem() {
		set(this, 'selectedItemIds', this.serviceRequest.childItems.map(item => item.service_item_id));
		let selectedItems = this.store.peekAll('service-item').filter(item => this.selectedItemIds.indexOf(item.id) >= 0);
		this.showToggleSelectedItems = selectedItems.length > 3;
		return selectedItems;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	formWorkspaceParams(/*options*/) {

	}

	@(task(function*() {
		let options = { page: this.nextPage };
		if(this.args.preview) {
			options.view = 'preview';
		}
		this.formWorkspaceParams(options);
		let currentUrl = this.router.location.getURL();
		let langParam = currentUrl.split('lang=')[1];
		if(currentUrl.includes('/preview?preview=true') && langParam) {
			options.lang = langParam
		}
		let childItemsData = yield this.item.getChildItems(options);
		let metaData = this.processChildItemsData(childItemsData);

		this.args.updateBundleStatus(metaData.meta.total_items);

		this.nextPageCount = metaData.nextPageCount;
		this.nextPage = metaData.nextPage;
		this.showSearchBox = metaData.meta.total_items > 50;
	}).enqueue()) getAdditionalItems;

	@(task(function*() {
		let options = { 
			search_term: this.searchTerm, 
			page: this.searchNextPage 
		};
		if(this.args.preview) {
			options.view = 'preview';
		}
		this.formWorkspaceParams(options);
		this.selectedItems = this.getSelectedItem();
		let childItemsData = yield this.item.getChildItems(options);
		let metaData = this.processChildItemsData(childItemsData, true);

		this.searchNextPage = metaData.nextPage;
		this.searchNextPageCount = metaData.childItems.length && metaData.nextPageCount;
		this.searchResults.addObjects(metaData.childItems);

		this.showSearchResults = true;

		run.next(() => {
			document.querySelector('.results-container').scrollIntoView();
			window.scrollTo(0, window.scrollY - 100);
		});

	}).drop()) searchAdditionalItems;

	processChildItemsData(childItemsData, isSearchResult = false) {
		let meta = childItemsData.meta;

		childItemsData.service_items.forEach(item => {
			item.form_id = item.id;
			item.id = item.display_id;
		});

		this.store.pushPayload(childItemsData);

		let childItemIds = childItemsData.service_items.map(item => item.id);

		let items = this.store.peekAll('service-item');
		let childItems = items.filter(item => childItemIds.includes(parseInt(item.id)));
		
		// Not mapping the child items to the parent item to retain the orginal list when the search results are cleared
		if(!isSearchResult)
			this.item.childItems.addObjects(childItems);

		childItems.forEach(item => {
			item.mandatory && this.addMandatoryItem(item.id, isSearchResult, item.customFields);
		});

		let currentItemsLength = isSearchResult ? (this.searchResults.length + childItems.length) : this.item.childItems.length;
		let nextPageCount = Math.min(CHILD_ITEM_PERPAGE_LIMIT, meta.total_items - currentItemsLength);
		let nextPage = meta.current_page + 1;

		return {
			childItems,
			nextPageCount,
			nextPage,
			meta
		}
	}

	async addMandatoryItem(id, shouldUpdateSelectedItems, childCustomFields) {
		let childItemModel = await this.getChildItemModel(id);
		this.serviceRequest.childItems.addObject(childItemModel);
		
		this.srForm.copyAllParentFields(this.serviceRequest, id, childCustomFields, this.args.triggerFormulaEvaluations);
		
		if(shouldUpdateSelectedItems)
			this.selectedItems = this.getSelectedItem();
	}

	async getChildItemModel(itemId) {
		let childItemModel = this.store.peekAll('fragments/service-request/child-item').findBy('service_item_id', itemId);

		if(!childItemModel) {
			let childItem = this.store.peekAll('service-item').findBy('id', itemId);
			let childItemSchema = await this.srForm.getSchema(childItem, { serviceRequest: this.serviceRequest });
			return childItemSchema?.model;
		}

		return childItemModel;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	@action
	onServiceRequestWSChange() {
		
	}

	@action
	searchItems(ev) {
		let term = ev.currentTarget.value.trim();
		if(ev.code === 'Enter') {
			if((term.length > MIN_SEARCH_TERM_LENGTH)) {
				this.searchNextPage = 1;
				this.searchTerm = term;
				this.searchResults = A([]);
				this.searchAdditionalItems.perform();
			}
			else if(term.length === 0) {
				this.clearSearch();
			}
		}
		else if(ev.code === 'Escape') {
			this.clearSearch();
		}
	}

	@action
	clearSearch() {
		const searchInput = document.getElementById('search-child-items');
		if(searchInput) {
			searchInput.value = '';
		}
		this.selectedItems = this.getSelectedItem();
		this.searchResults = A([]);
		this.showSearchResults = false;
	}

	@action
	toggleSelectedItems() {
		this.showToggleSelectedItems = false;
	}

}

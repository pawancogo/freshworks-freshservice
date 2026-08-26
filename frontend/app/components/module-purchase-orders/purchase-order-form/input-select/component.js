import Component from "@glimmer/component";
import { inject as service } from "@ember/service";
import { task, timeout } from "ember-concurrency";
import { not, or, reads } from "@ember/object/computed";
import { tracked } from '@glimmer/tracking';
import { action, computed, defineProperty, get, set } from '@ember/object';
import { fetchAllDevice42Data } from 'freshservice/utils/device42-utils';

const DEBOUNCE_MS = 250;

export default class InputSelectComponent extends Component {
	@service fetch;
	@service store;
	@service currentAccount;

	@tracked searchTerm = this.args.value;
	@tracked expandAll = false;

	@or("error", "args.extra.isValid") isError;
	@not("isError") notExtra;
	
	get extra() {
		return this.args.extra;
	}

	get row() {
		return this.args.row;
	}


	constructor() {
		super(...arguments);
		let column = this.args.column.valuePath;
		let validationsAttrs = get(this.row, "validations.attrs");
		let hasValidationPath = get(validationsAttrs, `${column}`);
		this.errorMessage = hasValidationPath ? hasValidationPath.messages : "";
		let error = hasValidationPath
		? reads(`row.validations.attrs.${column}.isValid`)
		: computed(function() {
				return true;
			});
		defineProperty(this, 'error', error);
	}

    @computed('extra.{softwares,products,hardwareModels,partModels,device42Software,isPoweredFromDevice42}','searchTerm.length')
	get optionsList() {
		const isPoweredFromDevice42 = this.extra && this.extra.isPoweredFromDevice42;
		
		if (this.searchTerm && this.searchTerm.length) {
			if (isPoweredFromDevice42) {
				return {
					hardwareModels: [],
					partModels: [],
					software: []
				};
			} else {
				return {
					product: [],
					software: []
				};
			}
		}
		
		if (isPoweredFromDevice42) {
			return {
				hardwareModels: this.extra?.hardwareModels || [],
				partModels: this.extra?.partModels || [],
				software: this.extra?.device42Software || []
			};
		} else {
			return {
				product: this.extra && this.extra.products,
				software: this.extra && this.extra.softwares
			};
		}
	}


	@task(function* (searchTerm) {
		yield timeout(DEBOUNCE_MS);
		
		const isPoweredFromDevice42 = this.extra && this.extra.isPoweredFromDevice42;
		
		if (isPoweredFromDevice42) {
			yield this.searchDevice42Items(searchTerm);
		} else {
			yield this.searchLegacyItems(searchTerm);
		}
	}).restartable()
	searchProductSoftware

	async searchDevice42Items(searchTerm) {
		// Use the common Device42 utility for search functionality
		const { hardwareModels, partModels, software } = await fetchAllDevice42Data(this.fetch, searchTerm);

		// Set results only if search term hasn't changed
		if (this.searchTerm === searchTerm) {
			set(this, 'optionsList.hardwareModels', hardwareModels);
			set(this, 'optionsList.partModels', partModels);
			set(this, 'optionsList.software', software);
		}
	}

	async searchLegacyItems(searchTerm) {
		let queryParams = { filter: 'managed', search_term: searchTerm };

		let softwares = await this.store.query('sam', queryParams);
		let resSoftware = softwares.map(item => {
			return { id: item.id, value: item.name, description: item.description };
		});

		//API v2 that is already available does not have support for search on query params.
		let productSearchUrl = `products/search?q=${searchTerm}`;
		let reqOptions = {
			method: 'GET'
		};
		let productsResults = await this.fetch.request(
			productSearchUrl,
			reqOptions
		);
		let resProducts = productsResults.products.map(item => {
			return { id: item.id, value: item.name, description: item.descriptionText };
		});

		if (this.searchTerm === searchTerm) {
			set(this, 'optionsList.product', resProducts);
			set(this,'optionsList.software', resSoftware);
		}
	}
		
    @action
	onTextEntered(value, dropdown, event) {
		//Stop space from opening and closing the dropdown as it is valid character in item name.
		if (event.code == 'Space') {
			event.stopImmediatePropagation();
		}
	}

	@action
	selectItem(groupOption, groupName, dropdown) {
		this.searchTerm = groupOption.value;
		this.args.tableActions.selectItem(groupOption, groupName, dropdown, this.args.row);
	}

	@action
	searchItems(event) {
		//current column's value path is item_name
		let currentRow = this.row && this.row.content;
        const value = event.target.value;
		if(value.trim() === this.searchTerm && currentRow.item_id) return;
		currentRow.setProperties({
			item_name: value,
			item_id: null,
			item_type: 3
		});
		this.searchTerm = value;
		if (value.length > 1) {
			if(!this.expandAll)
			    this.expandAll = true;
			this.searchProductSoftware.perform(value);
		} else if(this.expandAll) {
			this.expandAll = false;
		}
	}


}

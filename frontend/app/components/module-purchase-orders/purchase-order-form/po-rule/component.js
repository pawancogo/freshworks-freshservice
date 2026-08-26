import Component from '@glimmer/component';
import Table from 'ember-light-table';
import { get, computed, setProperties } from '@ember/object';
import { isPresent } from '@ember/utils';
import { alias } from '@ember/object/computed';
import { PO_TABLE_COLUMNS } from 'freshservice/constants/purchase-orders/details';
import {
	PURCHASE_DETAILS_TABLE_COLUMNS,
	NEW_PURCHASE_ITEM,
	ITEM_TYPE,
	D42_ITEM_TYPE_NAMES
} from 'freshservice/constants/purchase-orders/new';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { jsonStringify } from 'freshservice/utils/common';
import { DEFAULT_FILTER } from 'freshservice/constants/sam/list-filter';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { fetchAllDevice42Data } from 'freshservice/utils/device42-utils';

const PO_ORDERED_STATUS = 25;
export default class PoRule extends Component {
	@service store;
	@service intl;
	@service flashMessages;
	@service currentAccount;
	@service fetch;

	@tracked enableSync = true;
	@tracked softwares = null;
	@tracked products = null;
	
	// Device42 specific tracked properties
	@tracked hardwareModels = null;
	@tracked partModels = null;
	@tracked device42Software = null;

	@alias('args.purchaseItems') model;

	poOrderedStatusId = PO_ORDERED_STATUS;
	
	get isPoweredFromDevice42() {
		return this.currentAccount.hasTempFeature('itam_powered_from_device42');
	}
	columns = PURCHASE_DETAILS_TABLE_COLUMNS;

	get currencySymbol() {
        return this.args.currencySymbol;
	}
	
	get rows() {
		return this.table.rows;
	}

	@computed('args.{currencySymbol,currencySeparator}')
	get cols() {
		let columns = PURCHASE_DETAILS_TABLE_COLUMNS.map(column => {
			if (isPresent(column.labelKey)) {
				if (column.valuePath === 'total_cost' || column.valuePath === 'cost') {
					column.label = `${this.intl.t(column.labelKey)} (${
						this.currencySymbol
					})`;
				} else {
					column.label = this.intl.t(column.labelKey);
				}
			}
			
			if (column.isCurrencyField) {
                column.separator = this.args.currencySeparator;
			}
			return column;
		});
		return columns;
	}

    @computed('currencySymbol')
	get disabledColumns() {
		// Get translated column header keys
		let translateColumnLabels = (column) => {
			if (isPresent(column.labelKey)) {
				if (column.valuePath === 'total_cost' || column.valuePath === 'cost') {
					column.label = `${this.intl.t(column.labelKey)} (${this.currencySymbol})`;
				} else {
					column.label = this.intl.t(column.labelKey);
				}
			}
			return column;
		};
		const setupColumnLables = (column) => {
			if (column.isCurrencyField) {
                column.separator = this.args.currencySeparator;
			}
			return translateColumnLabels(column);
		};
		return PO_TABLE_COLUMNS.map(setupColumnLables);
	}

    @computed('currencySymbol')
	get ruleClass() {
		return this.args.poStatus != this.poOrderedStatusId ? 'rule-content' : 'disabled-table';
	}
	
	@computed('model', 'cols')
	get table() {
		let model = this.model;
		//If PO is in ordered status the purchase items Table needs to be non-editable
		let columns = this.args.poStatus == this.poOrderedStatusId ? this.disabledColumns : this.cols;
		return Table.create({ columns, rows: model, enableSync: this.enableSync});
	}

    @computed('model.[]')
	get disableRowDelete() {
		let poItemsCount = this.model.length;
		if (poItemsCount <= 1) {
			return true;
		}
		return false;
	}

    @computed('model.[]')
	get showAddButton() {
		let poItemsCount = this.model.length;
		if (poItemsCount < 15 && this.args.poStatus != this.poOrderedStatusId) {
			return true;
		}
		return false;
	}
	
    @computed('args.isValid','disableRowDelete','softwares', 'products', 'hardwareModels', 'partModels', 'device42Software', 'isPoweredFromDevice42')
	get extraBodyAttr() {
		let isValid = this.args.isValid;
		let disableRowDelete = this.disableRowDelete;
		let softwares = this.softwares;
		let products = this.products;
		
		// Device42 specific data
		let hardwareModels = this.hardwareModels;
		let partModels = this.partModels;
		let device42Software = this.device42Software;
		let isPoweredFromDevice42 = this.isPoweredFromDevice42;
		
		return {
			isValid,
			disableRowDelete,
			softwares,
			products,
			hardwareModels,
			partModels,
			device42Software,
			isPoweredFromDevice42
		};
	}

	constructor() {
		super(...arguments);
		this.loadOptions.perform();
	}

    @task(function*() {
		let onError = () => {
			this.flashMessages.danger(
				this.intl.t('fs.errors.something_went_wrong')
			);
		};

		if (this.isPoweredFromDevice42) {
			// Load all Device42 data on initialization
			yield this.loadAllDevice42Data();
		} else {
			// Load legacy data for non-Device42 accounts
			let softwares = null, products = null;

			let queryParams = { filter: jsonStringify(DEFAULT_FILTER),per_page:60 };
			softwares = yield this.store.query('sam', queryParams).catch(onError);
			products = yield this.store.query('product',{per_page:60}).catch(onError);

			if (softwares && softwares.length) {
				this.softwares = softwares.map(item => { return { id: item.id, value: item.name, description: item.description } });
			}
			if (products && products.length) {
				this.products = products.map(item => { return { id: item.id, value: item.name, description: item.descriptionText} });
			}
		}
	}).drop()
	loadOptions

	async loadAllDevice42Data() {
		// Use the common Device42 utility for initial data loading (no search term)
		const { hardwareModels, partModels, software } = await fetchAllDevice42Data(this.fetch);
		
		// Store the data
		this.hardwareModels = hardwareModels;
		this.partModels = partModels;
		this.device42Software = software;
	}



    @action
	addRow() {
		let purchaseItems = this.model;
		purchaseItems.createFragment(NEW_PURCHASE_ITEM);
	}

    @action
	deleteRow(row) {
		let rowLength = this.rows.length;
		let cont = row.get('content');
		this.model.removeObject(cont);
		if (rowLength == 1) {
			this.addRow();
		}
	}

	@action
	selectItem(item, type, dropdown, row) {
		let modelItem = row.get('content');

		// Determine item_type based on selection type
		let itemType;
		if (this.isPoweredFromDevice42) {
			if (type === D42_ITEM_TYPE_NAMES.SOFTWARE) {
				itemType = ITEM_TYPE.D42_SOFTWARE; // Device42 Software
			} else if (type === D42_ITEM_TYPE_NAMES.HARDWARE_MODELS) {
				itemType = ITEM_TYPE.D42_HARDWARE; // Device42 Hardware
			} else if (type === D42_ITEM_TYPE_NAMES.PART_MODELS) {
				itemType = ITEM_TYPE.D42_PART; // Device42 Part Models
			}
		} else {
			// Legacy behavior
			itemType = type == D42_ITEM_TYPE_NAMES.SOFTWARE ? ITEM_TYPE.SOFTWARE : ITEM_TYPE.PRODUCT;
		}

		setProperties(modelItem, {
			item_id: parseInt(get(item, 'id')),
			item_name: get(item, 'value'),
			item_type: itemType,
			description: item.description
		});

		row.set('content', modelItem);
		dropdown.actions.close();
		
		// Update product cost only for legacy products
		if (type == 'product') {
			this.args.updateProductCost(item, modelItem);
		}
	}
}

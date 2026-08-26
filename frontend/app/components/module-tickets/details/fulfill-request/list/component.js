import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';
import { action } from '@ember/object';
import { htmlSafe } from '@ember/template';

import { FULFILL_ASSET_REQUEST_URL, FULFILL_ASSET_PER_PAGE } from 'freshservice/constants/service-requests/common';
import { TOASTR_TIMEOUT } from 'freshservice/constants/common/details/tabs/assets';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';
import { enrichAndNormalizeDevices, buildD42FulfillmentUrl, fetchD42FilterCategoryName } from 'freshservice/utils/device42-utils';

const DEBOUNCE_TIMEOUT = 350;

export default class FulfillRequestListComponent extends Component {
	perPage = FULFILL_ASSET_PER_PAGE;

	@service intl;
	@service flashMessages;
	@service fetch;
	@service currentAccount;

	@tracked fetchedAssetList = [];
	@tracked assetSearchTerm = '';
	@tracked hasSearchTerm = false;
	@tracked page = 1;
	@tracked meta = {};
	@tracked d42CategoryName = null;

	hardwareCITypeId = this.args.hardwareCITypeId;
	consumbaleCITypeId = this.args.consumbaleCITypeId;
	isItemConsumable = this.args.isItemConsumable;

	constructor() {
		super(...arguments);
		this.makeFetchAssetCall();
		if (this.currentAccount?.isD42Enabled && this.args.requestedItem) {
			this.loadD42CategoryName.perform();
		}
	}

	get isProductAvailable() {
		if(this.currentAccount.isD42Enabled) return false;
		return isPresent(this.args.requestedItem.product.id) ? true : false;
	}

	get searchHelpText() {
		let helpText = '';
		if (this.hasSearchTerm) {
			helpText = this.intl.t(`fs.service_request.${this.isItemConsumable ? 'showing_results_for_all_consumable' : 'showing_results_for_all'}`);
		} else {
			let categoryName = '';
			if (this.currentAccount?.isD42Enabled) {
				categoryName = this.d42CategoryName ?? '';
			} else if (this.isProductAvailable) {
				categoryName = this.args.requestedItem.product.name;
			} else if (isPresent(this.args.requestedItem.ci_type)) {
				categoryName = this.args.requestedItem.ci_type.label;
			}
			helpText = this.intl.t('fs.service_request.showing_results_for', {
				category: categoryName
			});
		}
		return htmlSafe(helpText);
	}

	get searchPlaceholder() {
		return `fs.service_request.${this.isItemConsumable ? 'search_consumables' : 'search_hardware'}`;
	}

	get emptyStateImgSrc() {
		return this.hasSearchTerm ? '/a/assets/images/empty-states/no-results.svg'
			: '/a/assets/images/empty-states/no-assets.svg';
	}

	get emptyStateHelpText() {
		let helpText = '';
		helpText = this.hasSearchTerm ? 'fs.common.no_assets_in_search'
			: 'fs.service_request.no_assets_in_stock';
		return this.intl.t(helpText);
	}

	@(task(function* () {
		const name = yield fetchD42FilterCategoryName(this.args.requestedItem, this.fetch, this.intl);
		this.d42CategoryName = name;
	}).drop()) loadD42CategoryName;

	@(task(function* (qParams) {
		const queryParams = new URLSearchParams(qParams).toString();
		let url;

		if (this.currentAccount.isD42Enabled) {
			url = buildD42FulfillmentUrl(this.args.requestedItem, this.args.ticketModel, qParams.search_term);
		} else {
			// Legacy Assets API
			url = `${FULFILL_ASSET_REQUEST_URL}&${queryParams}`;
		}

		yield this.fetch.request(url)
			.then(async (results) => {
				// Handle both response formats
				const rawAssets = results.assets || results.devices || [];
				
				// Normalize Device42 response to match legacy format
				if (this.currentAccount.isD42Enabled && results.devices) {
					this.fetchedAssetList = await enrichAndNormalizeDevices(rawAssets, this.fetch, this.flashMessages, this.intl);
				} else {
					this.fetchedAssetList = rawAssets;
				}
				
				this.meta = results.meta;
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
			})
	}).drop()) loadAssetListForFulfillment;

	@(task(function* (event) {
		if (event.keyCode === keyStrokes.TAB) return;

		yield timeout(DEBOUNCE_TIMEOUT);

		const searchTerm = this.assetSearchTerm.trim();
		if (searchTerm.length > 2) {
			this.hasSearchTerm = true;
			this.page = 1; // Make page default to 1 while searching
			this.makeFetchAssetCall(searchTerm);
		}

		if (searchTerm.length === 0) {
			this.hasSearchTerm = false;
			this.makeFetchAssetCall();
		}

	}).restartable()) performAssetSearch;


	@action
	makeFetchAssetCall(searchTerm) {
		let params = {
			ticket_id: this.args.ticketId,
			ci_type_id: isPresent(this.args.requestedItem.ci_type) ? this.args.requestedItem.ci_type.id : null,
			page: this.page
		}

		if (this.isProductAvailable) {
			params.product_id = this.args.requestedItem.product.id;
		}

		if (isPresent(searchTerm)) {
			params.search_term = searchTerm;
			params.ci_type_id = this.isItemConsumable ? this.consumbaleCITypeId : this.hardwareCITypeId;
		}

		this.loadAssetListForFulfillment.perform(params);
	}

	@action
	onPageChange(page) {
		this.page = page;
		const searchTerm = this.hasSearchTerm ? this.assetSearchTerm.trim() : undefined;
		this.makeFetchAssetCall(searchTerm);
	}

}

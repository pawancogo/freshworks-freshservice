import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { action } from '@ember/object';
import { isEmpty } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import camelize from 'freshservice/utils/snakecase-camelcase';

import { DEFAULT_PER_PAGE, FIRST_PAGE } from 'freshservice/constants/app-components/associate-assets';

const DEBOUNSE_MS = 350;

export default class AppComponentsD42AssetReplacementModalComponent extends Component {
	@service intl;
	@service fetch;
	@service announcer;
	@service flashMessages;

	@tracked searchText = "";
	@tracked assetSearchResults = A([]);
	@tracked page = FIRST_PAGE;
	@tracked count = null;
	@tracked selectedAsset = null;
	@tracked assetTotalPages;
	
	perPage = DEFAULT_PER_PAGE;

	constructor() {
		super(...arguments);
		this.fetchAssets.perform();
	}

	get modalTitle() {
		return this.args.modalTitle || this.intl.t('fs.assets.find_replacement');
	}

	get assetListUrl() {
		let qParams = {
			page: this.page,
			per_page: this.perPage
		};
		
		if (this.searchText) {
			qParams['search_term'] = encodeURIComponent(this.searchText);
		}
		
		const queryString = Object.keys(qParams).map(q => `${q}=${qParams[q]}`).join('&');
		const url = `tickets/${this.args.entityId}/find-replacement?${queryString}`;
		
		return url;
	}

	@(task(function* () {
		yield this.fetch.request(this.assetListUrl)
			.then((results) => {
				if (isEmpty(results)) {
					this.assetSearchResults = A([]);
					this.announceSearchCompletion(0);
					return;
				}
				
				this.assetTotalPages = results.meta?.total_pages || 1;
				this.assetSearchResults = A((results.devices || []).map((device) => camelize(device)));
				this.count = results.meta?.total_count || results.devices?.length || 0;
				this.announceSearchCompletion(this.assetSearchResults.length);
			})
			.catch((error) => {
				if (error.errors?.[0].code === "invalid_value") {
					this.flashMessages.danger(error.errors[0].message);
				} else {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				}
			});
	}).restartable()) fetchAssets;

	@(task(function* (searchValue) {
		searchValue = searchValue?.trim();
		yield timeout(DEBOUNSE_MS);
		
		// Only search if 2+ characters OR completely empty (to clear search)
		const shouldSearch = searchValue.length > 1 || !searchValue;
		
		this.searchText = searchValue;
		
		if (shouldSearch) {
			this.page = FIRST_PAGE;
			this.selectedAsset = null; // Clear selection when searching
			yield this.fetchAssets.perform();
		}
	}).restartable()) onAssetSearch;

	@action
	resetAssetSearch() {
		this.searchText = "";
		this.page = FIRST_PAGE;
		this.selectedAsset = null;
		this.fetchAssets.perform();
	}

	@action
	setPageNav(page) {
		this.page = page;
		this.selectedAsset = null; // Clear selection when changing pages
		this.fetchAssets.perform();
	}

	@action
	onAssetSelect(asset) {
		this.selectedAsset = asset;
	}

	@action
	closeModal() {
		this.args.onClose?.();
	}

	@action
	handleAssociate() {
		if (this.selectedAsset) {
			// D42 modal is specifically for loaner service requests which use replaceAsset API
			// Backend replaceAsset expects: { item_id: deviceId } where deviceId is an integer
			const payload = {
				item_id: parseInt(this.selectedAsset.deviceId)
			};
			// Pass payload, count (always 1 for single device), and entityType ('ci' for devices)
			this.args.onAssociate?.(payload, 1, 'ci');
		}
	}

	announceSearchCompletion(count) {
		let message = this.intl.t('fs.assets.associate_assets.search_results_announced', { count });
		this.announcer.announce(message, 'polite');
	}

	@action
	keyPressed(event) {
		if (event.key === 'Enter') {
			event.preventDefault();
			const searchValue = event.target.value?.trim();
			
			// Only search if 2+ characters OR completely empty (to clear search)
			const shouldSearch = searchValue.length > 1 || !searchValue;
			
			this.searchText = searchValue;
			
			if (shouldSearch) {
				this.page = FIRST_PAGE;
				this.selectedAsset = null; // Clear selection when searching
				this.fetchAssets.perform();
			}
		}
	}
}

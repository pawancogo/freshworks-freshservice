import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { action } from '@ember/object';
import { isEmpty } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { run } from '@ember/runloop';
import camelize from 'freshservice/utils/snakecase-camelcase';

import { ASSET_LIST_URLS, DEFAULT_PER_PAGE, FIRST_PAGE,PAGINATION_ROUNDED_COUNT, ALL_ASSET_FILTER } from 'freshservice/constants/app-components/associate-assets';
import allyUtils from 'freshservice/utils/ally-utils';

const DEBOUNSE_MS = 350;

export default class AppComponentsAssociateAssetsModalComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service announcer;
	@service flashMessages;
	@service currentAccount;
	@service columnCustomizer;
	@service('services') servicesService;

	@tracked searchText = "";
	@tracked assetSearchResults   = [];
	@tracked selectedAssetType = [];
	@tracked assetTypes = [];
	@tracked assetsToAssociate = A([]);
	@tracked assetData = [];
	@tracked assetTableMeta;
	@tracked refreshMeta = false;
	@tracked page = FIRST_PAGE;
	@tracked count = 0;
	@tracked indeterminateSelection = false;
	@tracked isAllAssetsSelected = false;
	@tracked modalSubmitDisabled = true;
	@tracked paginationRoundCount=PAGINATION_ROUNDED_COUNT; // added fix as per bug FS-82523;
	@tracked assetTotalPages;
	previousSearch;
	perPage = DEFAULT_PER_PAGE;


	constructor() {
		super(...arguments);
		this.args.onAssociateAssetModalInit?.(this);
		this.getAssetType.perform();
	}

	get modalTitle() {
		return this.args.modalTitle || this.intl.t('fs.assets.associate_assets.title');
	}

	get isRequesterFilterSelected() {
		return this.selectedAssetType?.value === "requester_id" ? true : false;
	}

	get searchAssetPlaceHolderTxt() {
		return this.args.searchAssetPlaceHolderTxt || this.intl.t('fs.assets.associate_assets.search_assets');
	}

	get isLoanerSR() {
		return this.args.isLoanerSR || false;
	}

	get isServiceType() {
		return this.args.assetSubType === 'service';
	}

	get assetlistUrl() {
		let url, qParams;

		if ( !this.isLoanerSR ) {
			qParams = {
				entity: this.args.moduleName,
				per_page: this.perPage,
				page: this.page
			};
			url = `assets-to-associate?`;
			if ( this.isRequesterFilterSelected ) {
				qParams['user_id'] = this.selectedAssetType.id;
			} else if ( this.selectedAssetType?.id && this.selectedAssetType.id !== 'all' ) {
				qParams['asset_type_id'] = this.selectedAssetType.id;
			}
			const existingAssociatedAssets = this.args.filterExistingAssociatedAssets && this.args.filterExistingAssociatedAssets.length > 0;
			!existingAssociatedAssets && this.args.entityId && (qParams['entity_id'] = this.args.entityId);
			(this.refreshMeta || qParams.page === 1) && (qParams['include_meta'] = true);
			if(this.isServiceType) {
				qParams['asset_type'] = this.args.assetSubType
			}
			this.searchText && (qParams['search_term'] = encodeURIComponent(this.searchText));
			url += Object.keys(qParams).map(q => `${q}=${qParams[q]}`).join('&');
			existingAssociatedAssets && (
				url += '&' + (this.args.filterExistingAssociatedAssets.map(asset => `display_ids_to_exclude[]=${asset.display_id || asset.id}`).join('&'))
			)
			this.args.additionalFilterOptions && (url += this.args.additionalFilterOptions);
			return url;
		}

		if (this.selectedAssetType.id !== "all" && !this.isLoanerSR) {
			url = this.isRequesterFilterSelected ? ASSET_LIST_URLS.REQ_ASSETS_URL : ASSET_LIST_URLS.ASSET_TYPE_ASSETS_URL;
			url = this.intl.formatMessage(url, {
					ciTypeId: this.selectedAssetType.id,
					requesterId: this.selectedAssetType.id,
					page: this.page
				});
		}
		else {
			url = this.intl.formatMessage(ASSET_LIST_URLS.ALL_ASSETS_URL, {
					page: this.page
				});
		}

		if (this.args.additionalQueryParams) {
			url = `${url}&${this.args.additionalQueryParams}`;
		}
		if (this.searchText) {
			url = `${url}&search_term=${encodeURIComponent(this.searchText)}`;
		}
		return url;
	}

	defaultFilterOptions() {
		let filterOptions = ALL_ASSET_FILTER(this.intl);
		this.args.requesterFilterOptions && filterOptions.push(this.args.requesterFilterOptions)
		return filterOptions;
	}

	getSelectedAssetType() {
		const assetTypeOptionId = this.args.assetOptionIdToSelect || 'all';
		this.selectedAssetType = this.assetTypes.find((type) => type.id === assetTypeOptionId);
	}

	focusModalTrigger() {
		if (this.args.modalTriggerId) document.querySelector(this.args.modalTriggerId)?.focus();
	}

	announceSearchCompletion(resultCount) {
		const translationPath = allyUtils.searchResultTranslationPath(resultCount);
		this.announcer.a(this.intl.t(translationPath, { count: resultCount }), { delay: 1000 });
	}

	@(task(function* () {
		try {
			if(this.isServiceType) {
				const serviceTypes = yield this.servicesService.getServiceTypes.perform();
				this.assetTypes = serviceTypes.filter(({visible}) => visible).map(({ id, name }) => ({ id, label: name }));
			} else {
				let response = yield this.fetch.request("asset_types?filter=list_all");
				// When asset filter is disabled, we dont have to merge all additional options to asset types.
				// Edge case - If its loaner item without product mapping, all will be default filter in disabled state.
				let additionalOptions = this.args?.disableAssetFilter ? ALL_ASSET_FILTER(this.intl) : this.defaultFilterOptions();
				this.assetTypes = [...additionalOptions, ...response.asset_types];
			}
			this.getSelectedAssetType();
			(!this.isLoanerSR ?
				this.fetchAssetData.perform(this.page, true) : this.fetchAssetSuggestion.perform(this.assetlistUrl));
		}
		catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable()) getAssetType;

	@(task(function* (url) {
		yield this.fetch.request(url)
				.then((results) => {
					if ( isEmpty(results)){
						this.assetSearchResults= [];
						this.announceSearchCompletion(0);
						return;
					}
					this.assetTotalPages = results.meta.total_pages;
					this.assetsToAssociate.clear();
					this.assetSearchResults = results.assets.map((asset) => camelize(asset));

					/*
					* To prevent the asset list in the new form side modals from having duplicate assets,
					* filtering the API response data with previously associated assets.
					*/
					if (this.args.filterExistingAssociatedAssets?.length) {
						let associatedAssets = A(this.args.filterExistingAssociatedAssets);
						this.assetSearchResults = this.assetSearchResults.filter((item) => !associatedAssets.getEach('id').includes(item.id));
					}
					this.count = results.meta.total_items;
					this.isAllAssetsSelected = false;
					this.indeterminateSelection = false;
					this.modalSubmitDisabled = true;
					this.announceSearchCompletion(this.assetSearchResults.length);
				})
				.catch((error) => {
					if (error.errors?.[0].code === "invalid_value") {
						this.flashMessages.danger(error.errors[0].message);
					} else {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
					}
				})
	}).restartable()) fetchAssetSuggestion;

	@(task (function* (page, refreshMeta, moveFocusToTable) {
		this.page = page;
		this.refreshMeta = refreshMeta;
		this.resetAssetsToAssociate();
		this.modalSubmitDisabled = true;
		yield this.fetch.request(this.assetlistUrl).then((results) => {
			this.assetData = results.assets;
			this.announceSearchCompletion(this.assetData.length);
			if ( results.meta ) {
				this.assetTableMeta = results.meta;
				this.assetTableMeta['count'] = this.assetTableMeta['total_count'];
				run(() => this.store.unloadAll('asset-association-table-header'));
				let position = 1;
				this.store.pushPayload({
					'asset-association-table-header': results.meta?.labels.reduce((res, col) => {
						col.position = position;
						res.push(col);
						if ( col.nested_fields ) {
							col.nested_fields.forEach((nested_field) => {
								position++;
								nested_field.is_nested_field = true;
								nested_field.position = position;
								res.push(nested_field);
							});
						}
						position++;
						return res;
					}, [])
				});
				this.columnCustomizer.setDataInit();
			}
			this.refreshMeta = false;
			if(moveFocusToTable) {
				run.next(() => {
					document.querySelector('#ember-table-component.assets-list-table #ui-component-check-box-input')?.focus();//move the focus to the start of the table after pagination change
				});
			}
		}).catch( () => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.refreshMeta = false;
			this.assetTableMeta = {
				count: 0,
				labels: []
			};
			this.assetData = [];
		});
	}).restartable()) fetchAssetData;

	@(task(function* (term) {
		term = term?.trim();
		yield timeout(DEBOUNSE_MS);
		if(term.length > 1 || (this.previousSearch && !term)) {
			this.page = FIRST_PAGE;
			this.previousSearch = this.searchText;
			(!this.isLoanerSR ?
				this.fetchAssetData.perform(this.page, true) : this.fetchAssetSuggestion.perform(this.assetlistUrl));
		}

	}).restartable()) onAssetSearch;

	resetAssetsToAssociate() {
		this.assetsToAssociate.clear();
		this.assetsToAssociate = A([]);
	}

	@action
	keyPressed(event) {
		if (event.keyCode === 27)
			this.searchText = "";
	}

	@action
	resetAssetSearch(e) {
		e.preventDefault();
		e.stopPropagation();
		this.searchText = "";
		this.page = FIRST_PAGE;
		this.resetAssetsToAssociate();
		(!this.isLoanerSR ?
			this.fetchAssetData.perform(this.page, true) : this.fetchAssetSuggestion.perform(this.assetlistUrl));
	}

	@action
	onAssetTypeChange(assetType) {
		this.selectedAssetType = assetType;
		this.searchText = "";
		this.page = FIRST_PAGE;
		this.resetAssetsToAssociate();
		(!this.isLoanerSR ?
			this.fetchAssetData.perform(this.page, true) : this.fetchAssetSuggestion.perform(this.assetlistUrl));
	}

	@action
	setPageNav(page) {
		this.page = page;
		this.fetchAssetSuggestion.perform(this.assetlistUrl);
		if(page>=9) {
			this.paginationRoundCount = PAGINATION_ROUNDED_COUNT - 1;
		}
	}

	@action
	onAssetCheckboxClick(asset, event) {
		if(event.target.checked) {
			this.assetsToAssociate.pushObject(asset)
		} else {
			this.assetsToAssociate.removeObject(asset);
		}
		run.next(() => {
			// to show deselect option in selcet all checkbox
			this.indeterminateSelection = this.assetsToAssociate?.length && (this.assetsToAssociate.length < this.assetSearchResults?.length);
			this.isAllAssetsSelected = this.assetsToAssociate?.length === this.assetSearchResults?.length;
			this.modalSubmitDisabled = this.assetsToAssociate?.length ? false : true;
		});
	}

	@action
	onAssetRadioClick(asset, event) {
		if(event.target.checked) {
			this.assetsToAssociate.clear();
			this.assetsToAssociate.pushObject(asset);
			this.modalSubmitDisabled = false;
		} else {
			this.modalSubmitDisabled = true;
		}
	}

	@action
	onSelectAllAssetsClick(event) {
		this.assetSearchResults.forEach((asset) => {
			let assetCheckbox = document.querySelector(`.asset-list-item [id="associate-asset-checkbox-${asset.id}"]`);
			// when indeterminate selection is made in list, clicking it should deselect all selections
			if (this.indeterminateSelection) {
				event.target.checked = false;
			}
			assetCheckbox.checked = event.target.checked;
			if(event.target.checked) {
				this.assetsToAssociate.pushObject(asset);
			} else {
				this.assetsToAssociate.removeObject(asset);
			}
		});
		run.next(() => {
			this.modalSubmitDisabled = this.assetsToAssociate?.length ? false : true;
			this.indeterminateSelection = false;
		})
	}

	@action
	closeAssetModal(isCancelBtn) {
		this.args?.closeAssetModal?.(isCancelBtn);
		this.focusModalTrigger();
	}

	@action
	onRowSelection(selectedRows) {
		this.assetsToAssociate = selectedRows;
		this.indeterminateSelection = this.assetsToAssociate?.length && (this.assetsToAssociate.length < this.assetSearchResults?.length);
		this.isAllAssetsSelected = this.assetsToAssociate?.length === this.assetSearchResults?.length;
		this.modalSubmitDisabled = !this.assetsToAssociate?.length;
	}

	@action
	async onAssociateAssetSubmit() {
		if (this.assetsToAssociate.length) {
			await this.args.onAssetAssociate?.(this.assetsToAssociate.map((asset) => {
				asset.asset_id = asset.id;
				asset.display_id && (asset.id = asset.display_id);
				return asset;
			}));
			this.resetAssetsToAssociate();
			this.focusModalTrigger();
		}
	}
}

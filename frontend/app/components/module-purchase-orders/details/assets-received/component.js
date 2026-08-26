import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { inject as service } from "@ember/service";
import { task } from "ember-concurrency";
import { action } from "@ember/object";
import { openUrl } from "freshservice/utils/common";
import InfinityModel from "ember-infinity/lib/infinity-model";
import translatePaths from "freshservice/utils/translate-path-value";
import { TICKETSTATUSCODE, ALL_ASSET } from "freshservice/constants/purchase-orders/details";
import { ITEM_TYPE } from "freshservice/constants/purchase-orders/new";

const RECEIVE_ASSETS_CUSTOM_MODEL = "receive-assets-custom-model";
const ExtendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,
});

export default class AssetsReceived extends Component {
	@service router;
	@service currentAccount;
	@service intl;
	@service fetch;
	@service store;
	@service infinity;
	@service emberInfinityCustomStore;
	@service flashMessages;

	@tracked receivedProducts;
	@tracked receivedAssets;
	@tracked isInventorySelectionModalOpen = false; // Add this for modal state
	ticketStatusMapping = TICKETSTATUSCODE;
	@tracked currentProduct = null;
	@tracked nextPage = null;
	
	constructor() {
		super(...arguments);
		this.loadReceiveAssetsModel.perform();
		this.fetchReceivedProducts.perform();
	}

	// Add method to open associate modal
	@action
	openAssociateModal() {
		this.isInventorySelectionModalOpen = true;
	}

	// Add method to close associate modal
	@action
	closeAssociateModal() {
		this.isInventorySelectionModalOpen = false;
	}


	@task(function* (page = 1, per_page = 30) {
		this.emberInfinityCustomStore.flushRecords(RECEIVE_ASSETS_CUSTOM_MODEL);
		let receivedAssets = yield this.infinity.model(
			RECEIVE_ASSETS_CUSTOM_MODEL,
			{
				perPage: page,
				startingPage: per_page,
				store: this.emberInfinityCustomStore,
			},
			ExtendedInfinityModel
		);
		this.receivedAssets = receivedAssets;
	})
	loadReceiveAssetsModel;

	get noAssociatedSR() {
		return !this.receivedAssets || this.receivedAssets.length == 0;
	}

	get ITEM_TYPE() {
		return ITEM_TYPE;
	}

	/**
	 * Generate D42 URL for devices or parts
	 * @param {string} type - 'hardware' or 'part'
	 * @param {string|number} itemId - Optional model ID (hardware_model_id or part_model_id)
	 * @param {number} page - Page number (default: 1)
	 * @param {number} per_page - Items per page (default: 30)
	 * @returns {string} Complete URL
	 */
	getD42Url(type, itemId = null, page = 1, per_page = 30) {
		const poId = this.args.model.purchaseOrder.id;
		const isHardware = type === 'hardware';
		const endpoint = isHardware ? 'devices' : 'parts';
		const modelParam = isHardware ? 'hardware_model_id' : 'part_model_id';
		
		let url = `purchase_orders/${poId}/${endpoint}?`;
		let query = '';
		
		if (itemId) {
			query = `${modelParam}=${itemId}&`;
		}
		
		query += `page=${page}&per_page=${per_page}`;
		
		return url + query;
	}

	/**
	 * Transform D42 device or part to common asset format
	 * @param {string} type - 'hardware' or 'part'
	 * @param {Object} item - Raw device or part object from API
	 * @param {boolean} includeModelId - Whether to include model_id fields (default: false)
	 * @returns {Object} Transformed asset object
	 */
	transformD42Item(type, item, includeModelId = false) {
		const isHardware = type === 'hardware';
		
		const transformed = {
			...item,
			item_type: isHardware ? ITEM_TYPE.D42_HARDWARE : ITEM_TYPE.D42_PART,
			item_name: isHardware ? item.name : item.serial_no,
			item_id: isHardware ? item.device_id : item.part_id
		};
		
		// Optionally include model_id fields (useful for "All Items" view)
		if (includeModelId) {
			if (isHardware) {
				transformed.hardware_model_id = item.hardware_model_id;
			} else {
				transformed.part_model_id = item.part_model_id;
			}
		}
		
		return transformed;
	}

	@(task(function* (page = 1, per_page = 30) {
		let response = { assets: [] };
		
		if (this.args.isD42Enabled && this.currentProduct) {
			if(this.currentProduct.id !== '-1'){
				// D42: Different API based on item type
			const itemType = this.currentProduct.item_type;
			const itemId = this.currentProduct.id;
			
			try {
				if (itemType === ITEM_TYPE.D42_HARDWARE) {
					// Hardware model - call devices API
					response = yield this.fetch.request(this.getD42Url('hardware', itemId, page, per_page));
					response.assets = (response.devices || []).map(device => 
						this.transformD42Item('hardware', device)
					);
				} else if (itemType === ITEM_TYPE.D42_PART) {
					// Part model - call parts API
					response = yield this.fetch.request(this.getD42Url('part', itemId, page, per_page));
					response.assets = (response.parts || []).map(part => 
						this.transformD42Item('part', part)
					);
				}
			} catch (error) {
				response = { assets: [] };
			}

			}
			else{
				// D42: "All Items" - fetch both devices and parts with pagination
			const [devicesResponse, partsResponse] = yield Promise.all([
				this.fetch.request(this.getD42Url('hardware', null, page, per_page)),
				this.fetch.request(this.getD42Url('part', null, page, per_page))
			]);


			
			// Combine both responses
			const devices = (devicesResponse.devices || []).map(device => 
				this.transformD42Item('hardware', device, true)
			);
			
			const parts = (partsResponse.parts || []).map(part => 
				this.transformD42Item('part', part, true)
			);
			
			response = { assets: [...devices, ...parts] };
			
			// Check if we should continue pagination
			// Continue if EITHER API returned a full page (indicating more data available)
			// OR if we got any data from either API (in case one is exhausted but other isn't)
			const devicesHasMore = (devicesResponse.devices || []).length === per_page;
			const partsHasMore = (partsResponse.parts || []).length === per_page;
			
			// Continue pagination if either API has more data, OR if we got any data (for first page)
			if (devicesHasMore || partsHasMore ) {
				this.nextPage = page + 1;
			} else {
				this.nextPage = null;
			}

			}
			
		} else {
			// Legacy behavior
			let queryParams = {page, per_page};
			if(this.currentProduct.id !== '-1') queryParams.product_id = this.currentProduct.id;
			response = yield this.args.model.purchaseOrder.getReceivedAssets(queryParams);
		}
		
		if (this.currentAccount.isMultiWorkspaceMode) {
			response.assets.forEach(asset => {
				if (asset.workspace_id) asset['workspace'] = this.store.peekRecord('workspace', asset.workspace_id);
			});
		}
		let receivedAssets;
		if (page == 1) {
			receivedAssets = response.assets;
		} else {
			receivedAssets = [...this.receivedAssets.toArray(), ...response.assets];
		}
		this.emberInfinityCustomStore.pushRecords(
			RECEIVE_ASSETS_CUSTOM_MODEL,
			receivedAssets
		);
		// Simple assignment to avoid autotracking issues
		this.receivedAssets.clear();
		this.receivedAssets.pushObjects(receivedAssets);
		
		// Handle pagination for legacy and specific D42 items
		// Note: D42 "All Items" pagination is handled in the block above
		if (!(this.args.isD42Enabled && this.currentProduct && this.currentProduct.id === '-1')) {
			// Regular pagination for specific items or legacy
			if (response.assets.length == per_page) {
				this.nextPage = page + 1;
			} else {
				this.nextPage = null;
			}
		}
	}).drop())
	fetchReceivedAssets;

	@action
	loadMoreReceivedAssets() {
		this.nextPage && this.fetchReceivedAssets.perform(this.nextPage);
	}

	@(task(function* () {
		let response;
		
		if (this.args.isD42Enabled) {
			// D42: Hit inventory_summary API
			response = yield this.fetch.request(`purchase_orders/${this.args.model.purchaseOrder.id}/inventory_summary`);
			response.assets = response.inventory;
			response.assets?.unshift({id: '-1', name: this.intl.t('fs.assets.associate_assets.all_items')});

		} else {
			// Legacy: Hit assets_summary API
			response = yield this.args.model.purchaseOrder.getReceivedProducts();
			response.assets.unshift(translatePaths(ALL_ASSET, this.intl));
		}	
		this.receivedProducts = response.assets;
		if (!this.currentProduct) {
			this.currentProduct = this.receivedProducts[0];
			this.fetchReceivedAssets.perform();
		}
	}).drop())
	fetchReceivedProducts;

	@action
	openLegacyUrl(displayId) {
		openUrl("cmdb/items", displayId, false);
	}

	@action
	changeProduct(product, dropdown) {
		if (product.id !== this.currentProduct.id) {
			this.currentProduct = product;
			this.emberInfinityCustomStore.flushRecords();
			this.fetchReceivedAssets.perform();
		}
		dropdown.actions.close();
	}

	@action
	async deleteAsset(asset, assetType) {
		try {
			const poId = this.args.model.purchaseOrder.id;
			const assetId = asset.item_id;
			const isDevice = assetType === 'device';
			const type = isDevice ? 'devices' : 'parts';
			const type_id = isDevice ? 'device_ids': 'part_ids';
			const type_model_id = isDevice ? 'hardware_model_id': 'part_model_id';
			
			let deleteUrl = `purchase_orders/${poId}/${type}?${type_id}=${assetId}&${type_model_id}=${asset.hardware_model_id || asset.part_model_id}`;
			// Make DELETE request
			await this.fetch.request(deleteUrl, {
				method: 'DELETE'
			});

			// Remove the asset from the UI immediately
			this.receivedAssets = this.receivedAssets.filter(item => item.item_id !== assetId);
			this.flashMessages.success(this.intl.t('fs.d42.associations-panel.disassociated_successfully.ci'));
			
		} catch (error) {
			console.error('Failed to delete asset:', error);
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}
}


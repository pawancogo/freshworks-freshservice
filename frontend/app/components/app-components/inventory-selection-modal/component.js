import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { inject as service } from "@ember/service";
import { ITEM_TYPE } from "freshservice/constants/purchase-orders/new";

export default class AppComponentsInventorySelectionModalComponent extends Component {
	@service fetch;
	@service flashMessages;
	@service intl;
	
	@tracked selectedItemData = null; // Store complete item data as hash
	@tracked isD42AssociateTableModalOpen = false;
	@tracked selectedInventoryItem = null;

	constructor() {
		super(...arguments);
		// Auto-select the first available item when the modal opens
		if (this.inventoryItems.length) {
			const firstItem = this.inventoryItems[0];
			this.selectedItemData = {
				id: firstItem.item_id,
				name: firstItem.item_name,
				type: firstItem.item_type,
				typeName: firstItem.item_type === ITEM_TYPE.D42_HARDWARE ? 'HARDWARE' : 'PART',
				uniqueId: firstItem.uniqueId
			};
		}
	}

	get purchaseOrder() {
		return this.args.purchaseOrder;
	}

	// Get hardware models from purchase order items
	get hardwareModels() {
		const purchaseOrder = this.purchaseOrder;
		
		if (!purchaseOrder || !purchaseOrder.purchaseItems) return [];
		
		const items = purchaseOrder.purchaseItems.filter(item => item.item_type === ITEM_TYPE.D42_HARDWARE);
		return items;
	}

	// Get part models from purchase order items  
	get partModels() {
		const purchaseOrder = this.purchaseOrder;
		
		if (!purchaseOrder || !purchaseOrder.purchaseItems) return [];
		
		const items = purchaseOrder.purchaseItems.filter(item => item.item_type === ITEM_TYPE.D42_PART);
		return items;
	}

	// Get all inventory items (hardware + parts) with unique identifiers
	get inventoryItems() {
		const mapItems = (items, prefix) =>
			items.map(({ item_id, item_name, item_type }) => ({
				item_id,
				item_name,
				item_type,
				uniqueId: `${prefix}-${item_id}`
			}));

		return [
			...mapItems(this.hardwareModels, 'h'),
			...mapItems(this.partModels, 'p')
		];
	}

	// Select an inventory item using unique identifier
	@action
	selectItem(uniqueId) {
		
		// Find the item using the uniqueId
		const selectedItem = this.inventoryItems.find(item => item.uniqueId === uniqueId);
		
		if (selectedItem) {
			// Store selected item data as hash
			this.selectedItemData = {
				id: selectedItem.item_id,
				name: selectedItem.item_name,
				type: selectedItem.item_type,
				typeName: selectedItem.item_type === ITEM_TYPE.D42_HARDWARE ? 'HARDWARE' : 'PART',
				uniqueId: selectedItem.uniqueId
			};
		}
	}

	// Handle next step - close inventory modal and open D42 associate table modal
	@action
	handleNextStep() {
		
		if (this.selectedItemData) {
			// Find the selected inventory item using unique identifier
			const selectedItem = this.inventoryItems.find(item => item.uniqueId === this.selectedItemData.uniqueId);
			
			
			if (selectedItem) {
				// Store selected item
				this.selectedInventoryItem = selectedItem;
				this.args.onClose();		
				this.isD42AssociateTableModalOpen = true;
			}
		}
	}

	// Close D42 associate table modal
	@action
	closeD42AssociateTableModal() {
		this.isD42AssociateTableModalOpen = false;
		this.selectedInventoryItem = null;
		// Close the entire inventory selection modal
		this.args.onClose();
	}

	// Handle asset association from D42 associate table
	@action
	async handleAssetAssociation(ids, entityType) {
		
		if (!ids || !ids.length) return;

		try {
			const purchaseOrderId = this.purchaseOrder.id;
			const baseUrl = `purchase_orders/${purchaseOrderId}`;
			let url, payload;

			if (entityType === 'HARDWARE') {
				// For HARDWARE: POST /api/_/purchase_orders/{id}/devices?hardware_model_id={model_id}
				const hardwareModelId = this.selectedItemData?.id;				
				url = `${baseUrl}/devices?hardware_model_id=${hardwareModelId}`;
				payload = {
					device_ids: ids
				};
			} else {
				// For PART: POST /api/_/purchase_orders/{id}/parts?part_model_id={model_id}
				const partModelId = this.selectedItemData?.id;
				
				url = `${baseUrl}/parts?part_model_id=${partModelId}`;
				payload = {
					part_ids: ids
				};
			}

			await this.fetch.request(url, {
				method: 'POST',
				body: payload
			});

			this.flashMessages.success(this.intl.t('fs.d42.associations-panel.associated_successfully.ci'));
		} catch (error) {
			console.error('Error in handleAssetAssociation:', error);
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		} finally {
			this.closeD42AssociateTableModal();
		}
	}

	// Close modal
	@action
	closeModal() {
		this.args.onClose();
	}
}

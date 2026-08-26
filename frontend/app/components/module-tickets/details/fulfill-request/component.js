import Component from '@glimmer/component';
import moment from 'moment';
import EmberObject from '@ember/object';

import { tracked } from '@glimmer/tracking';
import { isPresent } from '@ember/utils';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { getOwner } from '@ember/application';

import { REQUESTED_ITEM_STAGE_KEY_BY_VALUE, ASSET_FULFILLMENT_FORM_FIELDS, SOFTWARE_FULFILLMENT_FORM_FIELDS } from 'freshservice/constants/service-requests/common';
import { fetchD42SoftwareDetails } from 'freshservice/utils/device42-utils';
const DEFAULT_SOFTWARE_QUANTITY = 1;
const ISO_DATE_FORMAT = "YYYY-MM-DD[T]HH:mm";

export default class FulfillRequestComponent extends Component {
	selectedAssets = A([]);
	quantity = this.args.assetQuantity;
	
	isItemConsumable = this.args.requestedItem.ci_type?.is_consumable;

	@service store;
	@service currentAccount;
	@service fetch;
	@service intl;
	@service flashMessages;

	@tracked fulfillAssetSubmitDisabled = true;
	@tracked selectedAssetsToFulfill = A([]);
	@tracked showAssetListPane = true;
	@tracked showSelectedAssetsPane = false;
	@tracked consumableReqItemQtyDetails = {};
	@tracked selectedAssetDetails = {};
	@tracked isLoadingSoftwareDetails = false;

	constructor() {
		super(...arguments);

		if(this.args.isAssetTypeSoftware) {
			if(this.currentAccount.isD42Enabled) {
				this.isLoadingSoftwareDetails = true;
				this.showFulfillAssetForm();
				this.showSoftwareFormD42();
			} else {
				this.showSoftwareForm();
			}
		}
	}


	get selectedAssetQty() {
		if (this.isItemConsumable) {
			let selectedCount = 0;
			Object.values(this.consumableReqItemQtyDetails).forEach(val => selectedCount += val);
			return selectedCount;
		}
		return this.selectedAssetsToFulfill.length;
	}

	get confirmFulfillmentDesc() {
		if(this.args.isAssetTypeSoftware) {
			return 'fs.service_request.confirm_fulfillment_desc.software';
		}
		return `fs.service_request.confirm_fulfillment_desc.${this.isItemConsumable ? 'consumables' : 'permanent'}`;
	}

	get isAssetEditFormPage() {
		return (!this.showAssetListPane && !this.showSelectedAssetsPane && !this.args.isAssetTypeSoftware)
	}

	@action
	updateConsumableQty(asset, targetElm) {
		let inputQty = parseInt(targetElm.target.value);
		let availableQty = asset.quantity; 

		if (isNaN(inputQty) || inputQty <= 0) inputQty = 1;

		if (inputQty > availableQty) inputQty = availableQty;

		let totalQty = this.selectedAssetQty + (inputQty - this.consumableReqItemQtyDetails[asset.id]);

		if (totalQty > this.quantity) {
			inputQty = Math.abs((totalQty - inputQty) - this.quantity);
		}

		targetElm.target.value = inputQty;
		this.consumableReqItemQtyDetails = { ...this.consumableReqItemQtyDetails, [asset.id]: inputQty }
	}
	
	@action
	updateAssociatedAsset(fulfilledAsset) {
		fulfilledAsset?.forEach((asset) => {
			this.store.pushPayload({ 'associated-assets': asset });
		});
	}

	async showSoftwareFormD42() {
		this.selectedAssetDetails = { ...SOFTWARE_FULFILLMENT_FORM_FIELDS };

		// Device42: Fetch software details from API
		const softwareDetails = await fetchD42SoftwareDetails(
			this.args.requestedItem.software_component_id,
			this.fetch,
			this.flashMessages,
			this.intl
		);
		
		if (softwareDetails) {
			this.selectedAssetDetails["software"] = softwareDetails;
		}

		this.isLoadingSoftwareDetails = false;
	}

	showSoftwareForm() {
		this.selectedAssetDetails = { ...SOFTWARE_FULFILLMENT_FORM_FIELDS };

		if (this.args.requestedItem.application) {
			this.selectedAssetDetails["software"] = {
				id: this.args.requestedItem.application.id,
				name: this.args.requestedItem.application.name
			};
		}
		this.showFulfillAssetForm();
	}

	@action
	selectAsset(asset, targetElm) {
		if (targetElm.target.checked) {
			this.selectedAssets.pushObject(asset);
			this.updateSelectedAssetList();
			if (this.isItemConsumable)
				this.consumableReqItemQtyDetails = { ...this.consumableReqItemQtyDetails, [asset.id]: 1 };
		} else {
			this.deleteAsset(asset);
		}
	}

	@action
	deleteAsset(asset) {
		const deletedAsset = this.selectedAssets.findBy('id', asset.id);
		this.selectedAssets.removeObject(deletedAsset);
		this.updateSelectedAssetList();
		if (this.isItemConsumable && isPresent(this.consumableReqItemQtyDetails[asset.id])) {
			this.consumableReqItemQtyDetails[asset.id] = null;
			this.consumableReqItemQtyDetails = { ...this.consumableReqItemQtyDetails };
		}
	}


	@action
	updateSelectedAssetList() {
		this.selectedAssetsToFulfill = this.selectedAssets;  //To trigger tracking
		this.fulfillAssetSubmitDisabled = !(this.selectedAssetsToFulfill.length > 0);
	}

	@action
	isAssetSelectionDisabled(asset) {
		if (isPresent(this.selectedAssetsToFulfill) && this.selectedAssetQty >= this.quantity) {
			return !isPresent(this.selectedAssetsToFulfill.findBy('id', asset.id));
		}
		return (this.quantity === 0); // if requested quantity is fulfilled, disabling checkbox for the assets. this.quantity will be 0 if requested quantity is fulfilled
	}

	@action
	isAssetSelected(asset) {
		if (this.selectedAssetsToFulfill?.findBy('id', asset.id)) {
			return true;
		}
		return false;
	}

	@action
	toggleViewItemsPage() {
		this.showAssetListPane = !this.showAssetListPane;
		this.showSelectedAssetsPane = !this.showAssetListPane;
	}

	showFulfillAssetForm() {
		this.showAssetListPane = false
		this.showSelectedAssetsPane = false;
	}

	@(task(function* () {
		if (this.isItemConsumable) {
			this.selectedAssetDetails = { displayId: null, stage: REQUESTED_ITEM_STAGE_KEY_BY_VALUE['FULFILLED'] };
		} else {
			
			this.selectedAssetDetails = EmberObject.extend({
				...ASSET_FULFILLMENT_FORM_FIELDS
			}).create(getOwner(this).ownerInjection());

			this.selectedAssetDetails['userId'] = parseInt(this.args.srItem.user.id);
			this.selectedAssetDetails['userName'] = this.args.srItem.user.name;
			this.selectedAssetDetails['assignedOn'] = moment().locale('en').format(ISO_DATE_FORMAT);
			this.selectedAssetDetails['departmentId'] = this.args.srItem.departmentId;

			if(this.args.srItem.departmentId) yield this.fetchDepartmentName(this.args.srItem.departmentId);
		}

		if (this.selectedAssetQty !== this.quantity) this.selectedAssetDetails['stage'] = REQUESTED_ITEM_STAGE_KEY_BY_VALUE['PARTIALLY_FULFILLED'];
		this.selectedAssetDetails['displayId'] = this.selectedAssets.mapBy('id').toString();
		this.showFulfillAssetForm();
	}).drop()) onNextPage;

	@action
	updateFulfilledAssetCount() {
		let fulfilledAsset = this.args.isAssetTypeSoftware ? DEFAULT_SOFTWARE_QUANTITY : this.selectedAssets.length;
		this.args.fulfillAssetCompletion(fulfilledAsset);
	}

	async fetchDepartmentName(deptId) {
		let department = this.store.peekRecord('department', deptId);
		if (!isPresent(department)) {
			department = await this.store.findRecord('department', deptId);
		}
		this.selectedAssetDetails['departmentName'] = department.name;
	}
}

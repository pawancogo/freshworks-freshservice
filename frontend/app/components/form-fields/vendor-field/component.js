import Component from '@ember/component';
import { inject as service } from '@ember/service';
import { get, set, setProperties, computed } from '@ember/object';
import poUtil from 'freshservice/utils/po-utils';
import { NEW_PURCHASE_ITEM, VENDORS_PER_PAGE } from 'freshservice/constants/purchase-orders/new';
import { alias, not } from '@ember/object/computed';
import { task,timeout } from 'ember-concurrency';
import { A } from '@ember/array';
import { getD42VendorAutocompleteUrl } from 'freshservice/constants/d42';

export default Component.extend({
	store: service(),
	fetch: service(),
	previousVendor: null,
	poModel: alias('object'),
	vendorsList: A([]),
	selectedVendor: null,
	vendorFormScope: null,
	canVendorUpdate: not('object.statusActions.vendorUpdate'),
	disableVendorDetails: not('poModel.vendorId'),
	currentAccount: service(),

	// Modal state
	showVendorModal: false,

	isPoweredFromDevice42: computed(function() {
    return this.currentAccount.hasTempFeature('itam_powered_from_device42');
  }),

	// Props for Vue VendorForm component
	vendorFormProps: computed('currentAccount.id', function() {
		return {
			// Core props for ModelFormMixin
			id: null,          // null for new vendor
			editMode: true,    // true for add/edit functionality
			createMode: true,  // true for creating new vendor
			asPage: true, 
			withoutSidePane: true,   // false for modal/embedded mode
			pageModel: "vendor",
			extraContext: {},			
			// Additional props
			accountId: this.currentAccount.id,
			isStrictVendor: true
		};
	}),

	baseVendors:A([]),
	searchVendors:task(function* (term="",url,vendors){
		if (this.isPoweredFromDevice42) {
			// Use the same URL construction as getD42VendorAutocompleteUrl to ensure proper encoding
			let url = getD42VendorAutocompleteUrl(term);
			const resp = yield this.fetch.request(url);
			if (resp && resp.results) {
				vendors = resp.results.map(item => ({ id: String(item.id), name: item.text }));
			}
		} else {
			if(!term && this.baseVendors.length){
				vendors = this.baseVendors
			}else{
				if(term){
					yield timeout(300);
				}
				url = `vendors${term?'/search':''}?${term?`q=${term}`:`per_page=${VENDORS_PER_PAGE}`}`;
				let resp = yield this.fetch.request(url);
				 vendors =  resp.vendors.map(item => ({ id: ""+item.id, name: item.name }));
				if (!term) set(this,'baseVendors',vendors);
			}
		}

		// Add selectedVendor to list if it's not already included (common for both D42 and non-D42)
		if(this.selectedVendor && !vendors.map(ven=>ven.id).includes(""+this.selectedVendor.id)) {
			let {id,name} = this.selectedVendor;
			vendors.push({id,name});
		}

		set(this,'vendorsList',vendors);
		return vendors;

	}),

	async init(){
		this._super(...arguments);
		let props = {
			'vendorFormScope': this.fs,
			'previousVendor': this.poModel.vendorId
		};
		if (!this.isPoweredFromDevice42) {
			props['previousVendorDetails'] = this.poModel.vendorDetails;
		}
		setProperties(this, props);
		if(this.poModel.vendorId) {
			if (this.isPoweredFromDevice42) {
				// For D42 accounts, use the D42 ITAM endpoint
				try {
					const res = await this.fetch.request(`itam/1.0/vendors/${this.poModel.vendorId}`);
					
					if (res?.vendor_id && res?.name) {
						this.selectedVendor = {
							id: String(res.vendor_id),
							name: res.name
						};
					} else {
						this.selectedVendor = null;
					}
				} catch (error) {
					console.error('Failed to fetch D42 vendor details:', error);
					this.selectedVendor = null;
				}
			} else {
				this.selectedVendor = await this.store.findRecord('vendor', this.poModel.vendorId);
			}
			this.searchVendors.perform(); // To handle display of selected Vendor in the list
		}else{
			this.searchVendors.perform();
		}

	},

	async resetPurchaseDetailsCost() {
		let purchaseItems = this.poModel.purchaseItems;
		let poAll = []
		let costUrl = `product_vendors?vendor_id=${this.poModel.vendorId}`;
		let options = {
			method: 'GET'
		}
		let productCosts = await this.fetch.request(costUrl, options)
		purchaseItems.forEach(item => {
			let poItem = {}
			poItem.item_id = get(item, 'item_id');
			poItem.item_type = get(item, 'item_type')
			poItem.item_name = get(item, 'item_name')
			poItem.description = get(item, 'description')
			poItem.cost = poItem.item_type == 1 ? this.getProductCost(poItem.item_id, productCosts.product_vendors) : 0;
			poItem.quantity = 1;
			poItem.tax_percentage = 0;
			poAll.push(poItem);
		})
		set(this, 'poModel.purchaseItems', poAll)
	},
	getProductCost(id, products) {
		let product = products.filter((item) => {
			return item.product_id == id;
		});
		return product.length ? parseFloat(product[0].price) : 0;
	},
	actions: {
		// Modal actions
		openVendorModal() {
			set(this, 'showVendorModal', true);
		},

		closeVendorModal() {
			set(this, 'showVendorModal', false);
		},

		// Vue component message callback
		handleVendorFormMessage(eventData, domString) {
			switch(eventData.action) {
				case 'closeVendorForm': {
					this.send('closeVendorModal')
					break;
				}
				case 'vendorCreated': {
					const newVendor = eventData.payload.vendor;
					if (newVendor) {
						this.vendorsList.pushObject({
							id: String(newVendor.vendor_id || newVendor.id),
							name: newVendor.name
						});
						set(this.poModel, 'vendorId', newVendor.vendor_id || newVendor.id);
						this.send('fillVendorDetails');
					}
					this.flashMessages.success(this.intl.t('fs.purchase_orders.vendor_created'));
					this.send('closeVendorModal')
					break;
				}
				case 'vendorCreationFailed': {  // ADD THIS CASE
					console.error('Vendor creation failed:', eventData.payload.error);
					// You could also show a flash message here
					this.flashMessages.danger(this.intl.t('fs.purchase_orders.vendor_creation_failed'));
					this.send('closeVendorModal')
					break;
				}
				default:
					console.log('handleVendorFormMessage', eventData, domString);
			}
		},

		fillVendorDetails: async function () {
			if (!this.poModel.vendorId) {
				let props = {
					'resetPurchaseDetailsTrigger': true
				};
				if (!this.isPoweredFromDevice42) {
					props['poModel.vendorDetails'] = '';
				}
				setProperties(this, props);
				return;
			}

			//On the new PO page we want to put 0s all over the place.
			if (this.poModel.vendorId && !this.previousVendor && !this.editAction) {
				this.send('resetPurchaseDetailsSection');
			}

			if (this.poModel.vendorId && this.previousVendor && this.previousVendor !== this.poModel.vendorId) {
				// Retain all the items only reset cost of each item
				this.resetPurchaseDetailsCost();
			}
			set(this, 'previousVendor', this.poModel.vendorId);
			 if (!this.isPoweredFromDevice42) {
				this.selectedVendor = await this.store.findRecord('vendor',this.poModel.vendorId);

				let addressString = poUtil.addAddressDetails(this.selectedVendor.address)
				let finalResult = poUtil.addContactDetails(this.selectedVendor, addressString, true);
				setProperties(this, {
					'poModel.vendorDetails': finalResult,
					'previousVendorDetails': finalResult
				})
			 }

		},
		cancelPDChange() {
			let props = {
				'vendorId': this.previousVendor
			};
			if (!this.isPoweredFromDevice42) {
				props['vendorDetails'] = this.previousVendorDetails;
			}
			setProperties(this.poModel, props);
		},
		resetPurchaseDetailsSection() {
			setProperties(this.poModel, {
				'shippingCost': 0,
				'discountPercentage': 0,
				'totalCost': 0,
				'taxPercentage': 0,
				'purchaseItems': [NEW_PURCHASE_ITEM]
			})
			let props = {
				'previousVendor': this.poModel.vendorId,
				'resetPurchaseDetailsTrigger': false
			};
			if (!this.isPoweredFromDevice42) {
				props['previousVendorDetails'] = this.poModel.vendorDetails;
			}
			setProperties(this, props);
		},

		onInput(term) {
			term || this.searchVendors.perform();
			return true;
		},

		onOpen() {
			this.searchVendors.perform();
			// //Imagine the case where searchs some vendor and then without selecting closes the
			// //select. The select still has stale options here we reload the vendor everytime
			// //the dropdown will be opened and search term has some value

		}

	}
});

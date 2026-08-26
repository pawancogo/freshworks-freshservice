import Component from '@ember/component';
import { inject as service } from '@ember/service';
import { get, set, computed } from '@ember/object';
import poUtil from 'freshservice/utils/po-utils'
import { task, timeout } from 'ember-concurrency';

const DEBOUNCE_DELAY = 350;

export default Component.extend({
	fetch: service(),
	store: service(),
	shipLocation: null,
	billLocation: null,
	searchLocations: task(function* (searchText = '') {
		yield timeout(DEBOUNCE_DELAY);
		if (searchText){
			return get(this, 'store').query('location', {
				q: searchText
			});
		}
	}).restartable(),

	locations: computed(function () {
		return get(this, 'store').findAll('location');
	}),
	addressFormScope: null,

	init() {
		this._super(...arguments);
		set(this, 'addressFormScope', get(this, 'fs'));
	},
	actions: {
		onShippingAddressChanged(selectedLocation) {
			let addressString = poUtil.addAddressDetails(selectedLocation.address)
			let finalResult = poUtil.addContactDetails(selectedLocation, addressString, true);

			set(this, 'shipLocation', selectedLocation);
			set(this, 'object.shippingAddress', finalResult)

			if (get(this, 'object.billingSameAsShipping')) {
				set(this, 'object.billingAddress', this.object.shippingAddress);
				set(this, 'billLocation', this.shipLocation);
			}
		},
		onBillingAddressChanged(selectedLocation) {
			let addressString = poUtil.addAddressDetails(selectedLocation.address)
			let finalResult = poUtil.addContactDetails(selectedLocation, addressString, true);
			
			set(this, 'billLocation', selectedLocation);
			set(this, 'object.billingAddress', finalResult)
		},

		updateShippingAddress(model, property, value) {
			set(model, property, value)
			if (get(this, 'object.billingSameAsShipping')) {
				set(this, 'object.billingAddress', get(this, 'object.shippingAddress'));
				set(this, 'billLocation', this.shipLocation);
			}
		},

		fillFromShipping(value) {
			set(this, 'object.billingSameAsShipping', value);
			if (value) {
				set(this, 'object.billingAddress', get(this, 'object.shippingAddress'));
				set(this, 'billLocation', this.shipLocation);
			} else {
				set(this, 'object.billingAddress', null);
				set(this, 'billLocation', null);
			}
		},
	}
});

import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from "@ember/object";
import { computed } from '@ember/object';
import { reads } from 'macro-decorators';

export default class slotAvailability extends Component {
	@service store;
	@service srForm;
	@service intl;
	@service currentUser;

	@reads('currentUser.isRtl') isRTL;

	otherSlotsText;

	constructor() {
		super(...arguments);

		this.serviceRequest = this.args.model;
		this.serviceItem = this.store.peekRecord('service-item', this.serviceRequest.itemId);

		this.otherSlotsText = this.intl.t(`fs.request_items.catalog_detail.loaner_sr.other_slots`, {'service_item': this.serviceItem.name});
	}

	get slotsStatusText() {
		if(this.srForm.areLoanerFieldsInValid) {
			return this.intl.t(`fs.request_items.catalog_detail.loaner_sr.no_slot_for_requested_time`, {'service_item': this.serviceItem.name});
		}
		else if(!this.isSlotAvailable) {
			return this.intl.t(`fs.request_items.catalog_detail.loaner_sr.no_slots`, {'service_item': this.serviceItem.name});
		} else {
			return this.intl.t(`fs.request_items.catalog_detail.loaner_sr.no_slot_for_time_chosen`, {'service_item': this.serviceItem.name});
		}
	}

	get showAlternateSlotsSection() {
		if(!this.srForm.areLoanerFieldsInValid && this.isSlotAvailable && (this.availableSlots.length > 0)) return true;
		return false;
	}

	@computed('srForm.slotsResponse', 'serviceRequest.availAsset')
	get showSlotContainer() {
		if(this.serviceRequest.availAsset) return false;

		if(this.srForm.slotsResponse) {
			if(this.isSlotAvailable && this.srForm.slotsResponse?.temp_asset_id) {
				this.serviceRequest.availAsset = this.srForm.slotsResponse.temp_asset_id;
				return false;
			}
			return true; //to show no slots error msg or alternate slots msg
		}
		
		return false;
	}

	get availableSlots() {
		return this.srForm.slotsResponse?.slots;
	}

	get isSlotAvailable() {
		return this.srForm.slotsResponse?.availability;
	}

	@action
	onSlotSelect(index, dropdown) {
		let selectedSlot = this.availableSlots[index];

		this.serviceRequest.fromDate = selectedSlot.from_date[1];
		this.serviceRequest.toDate = selectedSlot.to_date[1];
		this.serviceRequest.availAsset = selectedSlot.temp_asset_id;

		dropdown?.actions?.close();
	}
}

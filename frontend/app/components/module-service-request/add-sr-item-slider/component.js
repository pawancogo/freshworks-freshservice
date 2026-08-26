import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { MIN_RECORDS_FOR_FULLPAGE_LOAD } from 'freshservice/constants/service-requests/common';

export default class ModuleServiceRequestAddSrItemSlider extends Component {
	@service store;

	@tracked selectedSI = null;
	@tracked showSIList = true;
	@tracked showSIDetail	=	false;

	modalHeaderText = this.args.isAddItemRequest ? "fs.purchase_orders.add.add_item" : "fs.tickets.child_tickets.add_child_ticket";
	isAddChildSRRequest = this.args.isAddChildSRRequest;

	get showAssociateExisitngSR() {
		return this.isAddChildSRRequest && !this.args.newChildSR;
	}

	get modalBodyClass() {
		let classString = '';
		if(this.isAddChildSRRequest) {
			classString+= "add-or-associate-child-tickets ";
		}
		if(this.showSIList) {
			classString+= "add-item-list ";
		}
		else if(this.showSIDetail) {
			classString+= "add-req-item-detail";
		}

		return classString;
	}

	@(task(function*(serviceItemId) {
		this.selectedSI = yield this.store.findRecord('service-item', serviceItemId	, { reload : true });
	}).restartable()) fetchAddItemData;

	@action
	showSIDetailsInModal(serviceItemId) {
		this.fetchAddItemData.perform(serviceItemId);
		this.showSIListInModal(false);
	}

	@action
	showSIListInModal(bool) {
		this.showSIList = bool;
		this.showSIDetail = !bool;
	}

	willDestroy() {
		/**
		 * If the number of records is more than the threshold limit, the process of unloading the records from the ember-data is
		 * taking too long blocking the JS thread and render thread killing the browser instance eventually
		 * So, reloading the page instead and letting the browser take care of destroying the data
		 */
		if ((this.store.peekAll('choice').length + this.store.peekAll('custom-field').length) > MIN_RECORDS_FOR_FULLPAGE_LOAD) {
			window.location.reload();
		}
	}
}

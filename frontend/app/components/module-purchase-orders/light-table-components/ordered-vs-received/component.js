import Component from '@glimmer/component';

import {  computed, get } from '@ember/object';
import { inject as service } from "@ember/service";


export default class OrderedvsReceived extends Component {
	@service intl;
	receivedTxt = this.intl.t('fs.purchase_orders.list.status_map.received');
	partlyReceivedTxt = this.intl.t('fs.purchase_orders.list.status_map.partially_received');
	
	get rowData() {
        return this.args.row.content;
	}
	
	get quantity() {
        return this.rowData.quantity;
	}

	get received() {
        return this.rowData.received;
	}

	get tooltipText(){
		return this.quantity == this.received ? this.receivedTxt : this.received > 0 ? this.partlyReceivedTxt : '';
	}

	get orderedVsReceived () {
		return `${this.received} / ${this.quantity}`;
	}

	get statusIcon (){
		return  this.quantity == this.received ? 'checkmark-green' : this.received > 0 ? 'clock-red' : '';
	}
}

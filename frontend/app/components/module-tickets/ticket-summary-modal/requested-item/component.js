import Component from '@glimmer/component';

import { inject as service } from '@ember/service';

export default class AppComponentsTicketSummaryModalRequestedItemComponent extends Component {
	@service currentAccount;

	get itemQuantity(){
		return this.args.reqItem.quantity ? this.args.reqItem.quantity : '-';
	}

	get itemCostString() {
		if (this.args.reqItem.cost) {
			return this.currentAccount.currencySymbol + this.args.reqItem.cost;
		}
		return '-';
	}
}

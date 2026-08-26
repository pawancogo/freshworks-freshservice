import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ServiceItemsList extends Component {
	@service intl;
	@service currentAccount;

	item = this.args.item;

	get costInfo() {
		if (this.item.costVisibility && this.item.cost) {
			return `${this.currentAccount.currencySymbol} ${this.item.cost}`;
		}

		return null;
	}

	get deliveryInfo() {
		if (this.item.deliveryTimeVisibility && this.item.deliveryTime) {
			return `${this.item.deliveryTime} ${this.intl.t('fs.common.date.hours_short')}`;
		}

		return null;
	}

	get costAndDeliveryEmpty() {
		if(this.costInfo || this.deliveryInfo || this.args.sliderView) {
			return null;
		}

		return '--';
	}
}

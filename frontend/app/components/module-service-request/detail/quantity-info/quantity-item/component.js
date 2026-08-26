import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class QuantityItemComponent extends Component {
	@service store;
	@service currentAccount;

	model = this.args.model;

	get showPrice() {
		return this.item.costVisibility && this.item.cost;
	}

	get item() {
		return this.args.item || this.store.peekAll('service-item').findBy('id', this.model.service_item_id);
	}
}

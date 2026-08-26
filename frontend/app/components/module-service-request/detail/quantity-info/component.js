import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from "@ember/object";

export default class ServiceItemQuantityComponent extends Component {

	@service currentAccount;
	@service store;
	@service intl;

	item = this.args.item;
	model = this.args.model;
	sliderView = this.args.sliderView;
	viewDetailsText = this.intl.t('fs.common.view_details');
	hideDetailsText = this.intl.t('fs.common.hide_details');

	@tracked showItemsDetails;

	constructor() {
		super(...arguments);
		
		this.showItemsDetailsOnInit();
	}
	
	get childItems() {
		return this.model.childItems;
	}

	get price() {
		let qty = (this.model.quantity > 0) ? this.model.quantity : 1;
		let price = qty * this.item.cost;
		this.model.childItems?.forEach(item => {
			let itemModel = this.getChildServiceItem(item);
			if(itemModel.costVisibility && itemModel.cost) {
				price += item.quantity * itemModel.cost;
			}
		});

		return price;
	}

	get showPrice() {
		let showPrice = this.item.costVisibility && this.item.cost;
		if(!showPrice)
			showPrice = this.model.childItems?.any(item => {
				let itemModel = this.getChildServiceItem(item);
				return itemModel.costVisibility && itemModel.cost;
			});
		return showPrice;
	}

	get showQuantity() {
		let showQty = this.item.allowQuantity;
		if(!showQty)
			showQty = this.model.childItems?.any(item => this.getChildServiceItem(item).allowQuantity);
		return showQty;
	}

	get showViewDetailsTrigger() {
		return this.showPrice || this.showQuantity || this.item.isBundle;
	}

	get viewHideDetailsText() {
		return this.showItemsDetails ? this.hideDetailsText : this.viewDetailsText;
	}

	getChildServiceItem(childSRModel) {
		return this.store.peekAll('service-item').findBy('id', childSRModel.service_item_id);
	}

	showItemsDetailsOnInit() {
		if(this.sliderView) {
			if(!this.item.isBundle && (this.showPrice || this.showQuantity) ) {
				this.showItemsDetails = true;
			} else {
				this.showItemsDetails = false;
			}
		} else {
			this.showItemsDetails = true;
		}
	}

	@action
	toggleItemsDetails() {
		this.showItemsDetails = !this.showItemsDetails;
	}
}

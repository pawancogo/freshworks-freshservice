import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { action } from "@ember/object";

const MIN_QUANTITY = 1;
const MAX_QUANTITY = 999999999;

export default class QuantityButtonsComponent extends Component {
	@service currentAccount;
	@service announcer;
	@service intl;

	model = this.args.model;
	item = this.args.item;

	@tracked itemQty = this.model.quantity;

	get price() {
		let qty = (this.itemQty > 0) ? this.itemQty : 1;
		return qty * this.item.cost;
	}

	@action
	addQty() {
		this.itemQty = parseInt(this.itemQty) + 1;
		this.setModelQty(this.itemQty);
		this.announceQuantityUpdate();
	}

	@action
	removeQty() {
		if(this.itemQty == MIN_QUANTITY){
			return;
		}
		
		this.itemQty = parseInt(this.itemQty) - 1;
		this.setModelQty(this.itemQty);
		this.announceQuantityUpdate();
	}

	@action
	validateQty() {
		if(this.itemQty < MIN_QUANTITY)
			this.itemQty = MIN_QUANTITY;
		else if(this.itemQty > MAX_QUANTITY) 
			this.itemQty = MAX_QUANTITY;
		else
			this.itemQty = parseInt(this.itemQty);
		
		this.setModelQty(this.itemQty);
	}

	setModelQty(itemQty) {
		this.model.quantity = itemQty;
		this.executeBRonQty();
	}

	announceQuantityUpdate() {
		const announceUpdate = this.intl.t('fs.request_items.catalog_detail.quantity_updated', {count: this.itemQty});
		this.announcer.a(announceUpdate);
	}

	executeBRonQty() {
		if (this.currentAccount.hasFeature('business_rules')){
			this.model.cost = this.price;
			this.model?.brExecutor?.execute(this.model.brExecutor.formFields, this.model, 'quantity');
		}
	}

}

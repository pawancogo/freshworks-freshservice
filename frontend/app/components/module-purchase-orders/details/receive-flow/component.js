import Component from "@glimmer/component";
import { inject as service } from "@ember/service";
import { task } from "ember-concurrency";
import Table from "ember-light-table";
import { getOwner } from "@ember/application";
import { validator, buildValidations } from "ember-cp-validations";
import { action } from "@ember/object";
import translatePaths from "freshservice/utils/translate-path-value";
import { tracked } from '@glimmer/tracking';
import { computed, set, get } from "@ember/object";
import { isPresent } from '@ember/utils';

//constants
import { RECEIVE_PO_TABLE_COLUMNS } from "freshservice/constants/purchase-orders/receive-po";

export default class ReceiveItems extends Component {
    @service router;
    @service currentAccount;
    @service intl;
    @service fetch;
	@service store;
	@service flashMessages;
	
    @tracked toggleModal;
	@tracked errorType;
	@tracked showPayloadWarningModal;
	
	get isD42Mode() {
		return this.args.isD42Enabled === true;
	}
	
	get modalState() {
		// For D42 accounts, use the prop if provided, otherwise use internal state
		// For non-D42 accounts, always use internal state
		if (this.isD42Mode && isPresent(this.args.toggleModal)) {
			return this.args.toggleModal;
		}
		return this.toggleModal;
	}
	
	set modalState(value) {
		// For D42 accounts, call the callback if provided, otherwise update internal state
		// For non-D42 accounts, always update internal state
		this.toggleModalState(value);
	}

	/**
	 * Helper method to handle modal toggle logic for both D42 and non-D42 modes
	 * @param {boolean} value - The modal state value to set
	 */
	toggleModalState(value) {
		if (this.isD42Mode && this.args.onToggleModal) {
			this.args.onToggleModal(value);
		} else {
			this.toggleModal = value;
		}
	}
    
    columns = RECEIVE_PO_TABLE_COLUMNS;

    invalidErrorMsg = this.intl.t("fs.purchase_orders.errors.invalid_error");
    exceededErrorMsg = this.intl.t("fs.purchase_orders.errors.exceeded_error");

    constructor() {
        super(...arguments);
        translatePaths(RECEIVE_PO_TABLE_COLUMNS, this.intl);
	}
	
	@computed('arg.model')
	get purchaseOrder() {
		return this.args.model.purchaseOrder;
	}


	@(task(function*(isConfirmAction) {
		let validationsJson = {purchaseItems : validator('has-many')};
		let Validations = buildValidations(validationsJson);
		this.purchaseOrder.reopen(Validations);

		let { validations } = yield this.purchaseOrder.validate();
		let errorType = null;
		if (validations.isValid) {
			let allItemsReceived = this.purchaseOrder.purchaseItems.filter(function(obj) {
				let pendingItems = (obj.quantity - obj.received - (obj.currentReceived || 0));
				return pendingItems == 0 && obj;
			});

			if(allItemsReceived.length == this.purchaseOrder.purchaseItems.length && !isConfirmAction){
				set(this, 'showPayloadWarningModal', true);
				return false;
			}
				let receivedItems = this.purchaseOrder.purchaseItems.filter(function(obj) {
					return parseInt(obj.currentReceived) > 0 && obj;
				});

				let receivePayload  = receivedItems.length >0 && receivedItems.map(item => ({received:parseInt(item.currentReceived), line_item_id:item._id}));
				if(receivePayload){
					this.purchaseOrder.receiveItems({
						'purchase_items': receivePayload,
					}).then((data) => {
						    this.purchaseOrder.purchaseItems.rollbackAttributes();
							getOwner(this).lookup("route:purchase_orders.show").refresh();
							this.store.pushPayload(data);
							let po = this.store.peekRecord('purchase-order',this.purchaseOrder.id);
							po.allowedActions = data.meta.actions;
							po.allowedStatus = data.meta.next_eligible;
							po.status = data.purchase_order.status;
						set(this, 'args.model.purchaseOrder', this.store.peekAll('purchaseOrder').filterBy('id'))
						let successMsg = get(this, 'intl').t('fs.purchase_orders.receive_msg');
							this.flashMessages.success(successMsg);
							this.toggleModalState(false);
					}).catch(() => {
						let errorMsg = get(this, 'intl').t('fs.errors.something_went_wrong');
						get(this, 'flashMessages').danger(errorMsg);
					});
				} else{
					errorType = 'empty';
				}
			} else {
				if(validations.messages.indexOf(this.invalidErrorMsg)!=-1 && validations.messages.indexOf(this.exceededErrorMsg)!=-1){
					errorType = 'multiple'
				}else if(validations.messages.indexOf(this.invalidErrorMsg)!=-1){
					errorType = 'invalid'
				}else if(validations.messages.indexOf(this.exceededErrorMsg)!=-1){
					errorType = 'exceeded'
				}
			}
			this.errorType = errorType;
}).drop()) receiveItems;


	@computed ('model.purchaseOrders')
	get table(){
		let table = Table.create({ columns : this.columns, rows: this.purchaseOrder.purchaseItems });
		return table;
	}

	@computed ('errorType')
	get errorMsg (){
		return this.errorType ? this.intl.t(`fs.purchase_orders.errors.${this.errorType}_error`) : null;
	}

	@action
	cancelReceive() {
		this.errorType = null;
		this.purchaseOrder.purchaseItems.rollbackAttributes();
    }

    @action
    closeReceiveModal() {
        this.errorType = null;
        this.purchaseOrder.purchaseItems.rollbackAttributes();
		this.toggleModalState(false);
		this.showPayloadWarningModal = false;
    }

    @action
    toggleReceiveModal() {
        this.toggleModal = !this.toggleModal;
    }
}

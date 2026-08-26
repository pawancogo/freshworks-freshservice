import Route from '@ember/routing/route';
import RSVP from 'rsvp';
import { inject as service } from '@ember/service';
import { set, get } from '@ember/object';
import { task } from 'ember-concurrency';

export default class NewRoute extends Route {
	queryParams = {
		ticketId: {
			refreshModel: false
		},
		ticketDisplayId: {
			refreshModel: false
		},
		clone_id: {
			refreshModel: false
		},
	}

	@service store;
	@service router;
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;

	beforeModel() {
		if (!this.currentUser.hasAbility('create_and_edit_purchase_orders')) {
			if (this.currentUser.hasAbility('view_purchase_orders')) {
				this.transitionTo('purchase_orders.index');
				this.flashMessages.info(this.intl.t('fs.errors.not_allowed'));
			}
			else{
				((typeof toastr === 'object') && toastr.error(this.intl.t('fs.errors.generic_error')));
				window.location.href = '/helpdesk/dashboard';
			}
		}
	}

	model(params) {
		const purchaseOrder = params.clone_id ? this.clonePurchaseOrder.perform(params.clone_id) : this.store.createRecord('purchase-order')
		return RSVP.hash({
			purchaseOrder: purchaseOrder,
			purchaseOrderFields: this.store.query('purchase-order-field', {}),
			currencyList: this.store.findAll('currency', {reload:true}),
			ticketId: params.ticketId,
			ticketDisplayId: params.ticketDisplayId,
			isCloned: !!params.clone_id
		}).catch((e) => {
			if (e.errors && e.errors[0].status === '500') {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
				this.router.transitionTo('purchase_orders.index');
			}
		});
	}

	@(task(function* (id) {
		let purchaseOrder;
		try {
			purchaseOrder = yield this.store.findRecord('purchase-order', id);
			purchaseOrder = yield purchaseOrder.copy(true, {
				copyByReference:['po_currency'],
				ignoreAttributes: [
					'id',
					'createdAt',
					'updatedAt',
					'vendors',
					'hasDirtyAttributes',
					'allowedActions',
					'allowedStatus',
					'savedCustomFields',
					'attachements',
					'cloudAttachments',
					'status'
				]
			});
			set(purchaseOrder, 'name', `Copy of ${get(purchaseOrder, 'name')}`);
		} catch {
			get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.generic_error'));
			get(this,'router').transitionTo('purchase_orders.index');
		}
		return purchaseOrder;
	}))
	clonePurchaseOrder

	setupController(controller,model) {
		if(!get(model, 'isCloned')) {
			let helpdeskCurrency = this.currentAccount.currencySymbol;
			let hCurrency=model.currencyList.filterBy('symbol',helpdeskCurrency).firstObject;
			set(model,'purchaseOrder.poCurrency',hCurrency);
		}
		super.setupController(controller,model);
	}

}


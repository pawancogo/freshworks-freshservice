import Route from '@ember/routing/route';
import RSVP from 'rsvp';
import { inject as service } from '@ember/service';

export default class ShowRoute extends Route {

	@service store;
	@service router;
	@service currentUser;
	@service flashMessages;
	@service intl;

	beforeModel() {
		if (!this.currentUser.hasAbility('view_purchase_orders')) {
			((typeof toastr === 'object') && toastr.error(this.intl.t('fs.errors.generic_error')));
			window.location.href = '/helpdesk/dashboard';
		}
	}

	model(params) {
		return RSVP.hash({
			purchaseOrder: this.store.findRecord('purchaseOrder', params.po_id),
			purchaseOrderFields: this.store.findAll('purchaseOrderField')
		}).catch((e) => {
			if (e.errors && e.errors[0].status === '500') {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
				this.router.transitionTo('purchase_orders.index');
			}
		});
	}
}
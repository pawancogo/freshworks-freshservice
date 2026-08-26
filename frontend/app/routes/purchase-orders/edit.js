import Route from "@ember/routing/route";
import RSVP from "rsvp";
import { inject as service } from "@ember/service";

export default class EditRoute extends Route {
	
	@service store;
	@service router;
	@service currentUser;
	@service flashMessages;
	@service intl;

	beforeModel(params) {
		if (
			!this.currentUser.hasAbility("create_and_edit_purchase_orders")
		) {
			if (this.currentUser.hasAbility("view_purchase_orders")) {
				this.transitionTo(
					"purchase_orders.show",
					params.to.params.purchase_order_id
				);
				this.flashMessages.info(
					this.intl.t("fs.errors.not_allowed")
				);
			} else {
				typeof toastr === "object" &&
					toastr.error(this.intl.t("fs.errors.generic_error"));
				window.location.href = "/helpdesk/dashboard";
			}
		}
	}

	model(params) {
		return RSVP.hash({
			purchaseOrder: this.store.findRecord(
				"purchase-order",
				params.purchase_order_id
			),
			purchaseOrderFields: this.store.query(
				"purchase-order-field",
				{},
				{ reload: true }
			),
		}).catch((e) => {
			if (e.errors && e.errors[0].status === "500") {
				this.flashMessages.danger(
					this.intl.t("fs.errors.something_went_wrong")
				);
			} else {
				this.router.transitionTo("purchase_orders.index");
				this.flashMessages.danger(
					this.intl.t("fs.errors.generic_error")
				);
			}
		});
	}
}

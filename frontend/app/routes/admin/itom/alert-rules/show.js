import Route from '@ember/routing/route';
import { run } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

export default class ShowRoute extends Route {
	@service store;
	@service("alerts") alertsService;

	model({ rule_id }) {
		if (rule_id !== "new") {
			return this.store
				.findRecord("alertRule", rule_id, { reload: true })
				.catch(this.handleError.bind(this));
		} else {
			this.transitionTo("admin.itom.alert-rules.index");
		}
	}

	handleError(e) {
		let status = e.errors[0].status;
		if (status >= HTTP_STATUS_CODES.InternalServerError) {
			run.next(() => {
				let errorText = this.intl.t("fs.errors.service_unavailable");

				this.flashMessages.clearMessages();
				this.flashMessages.danger(errorText, { timeout: 20 * 1000 });
			});
		}
	}

}

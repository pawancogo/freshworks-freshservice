import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class PostIncidentReportRoute extends Route {
	@service currentAccount;
	@service flashMessages;
	@service intl;
	@service store;

  async model() {
	let ticketModel = this.modelFor('tickets.show');
    let postIncidentReportModel = await this.store.findRecord('post-incident-report', ticketModel.postIncidentReportId, {
      adapterOptions: {
        ticketId: ticketModel.id
      }
    });

		return {
			ticketModel,
			postIncidentReportModel,
		};
	}

	async afterModel(model, transition) {
		if (
			+model.postIncidentReportModel?.updatedBy?.get('id') ===
			this.currentAccount.systemUser?.id
		) {
			transition.abort();
			this.transitionTo(
				'tickets.show.post-incident-report.edit',
				model.ticketModel.displayId
			);
			return;
		}
	}
}

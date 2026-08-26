import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class PostIncidentReportRoute extends Route {
	@service currentAccount;
	@service flashMessages;
	@service intl;

  get ticketModel() {
		return this.modelFor('tickets.show');
	}

	beforeModel(transition) {
		if (
			!this.currentAccount.hasFeature('major_incident') ||
			this.ticketModel.isActive
		) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo('dashboard.index');
			return;
		}
	}

	async model() {
		let [, postIncidentReportModel] = await Promise.all([
			import('froala-editor'),
			this.loadPostIncidentReport(),
		]);
	
		return {
			ticketModel: this.ticketModel,
			postIncidentReportModel,
		};
	}
	
	loadPostIncidentReport() {
		const pirReference = this.ticketModel.belongsTo('postIncidentReport');
		return pirReference.load({
			adapterOptions: {
				ticketId: this.ticketModel.id,
			},
		});
	}
}

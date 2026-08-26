import { tracked } from '@glimmer/tracking';
import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { FREDDY_STATES } from 'freshservice/constants/post-incident-report';

export default class PostIncidentReportRoute extends Route {
	@tracked pirStatus = null;

	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;
	@service store;

	get ticketModel() {
		return this.modelFor('tickets.show');
	}

	async beforeModel(transition) {
		if (
			!this.currentAccount.hasFeature('major_incident') ||
			this.ticketModel.isActive
		) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo('dashboard.index');
			return;
		}
		const ticketId = this.ticketModel.displayId;
		if(this.ticketModel.postIncidentReportId) {
			this.redirectToPirEdit(transition, ticketId);
			return;
		}
		if(this.currentUser.hasScopedAbilities(['freddy_post_incident_report'], this.ticketModel)) {
			this.pirStatus = await this.ticketModel.getPirStatus();
			if(this.pirStatus.post_incident_report?.report_state === FREDDY_STATES.COMPLETED) {
				this.redirectToPirEdit(transition, ticketId);
				return;
			}
		}
	}

	async model() {
		let pirTemplate = '';
		const promises = [import('froala-editor'), this.store.findAll('post-incident-report-template', {
			adapterOptions: {
				workspaceId: this.ticketModel.workspaceId
			}
		})];
		let [, ticketPirTemplates] = await Promise.all(promises).catch(() => {
			this.flashMessages.danger(
				this.intl.t('fs.errors.something_went_wrong')
			);
		});
		if (ticketPirTemplates && ticketPirTemplates.templates) {
			pirTemplate = ticketPirTemplates.templates[0]?.template;
		}
		let postIncidentReportModel = this.store.createRecord(
			'post-incident-report',
			{
				subject: this.ticketModel.subject,
				ticketId: this.ticketModel.displayId,
				contentHtml: pirTemplate
			}
		);
		return {
			ticketModel: this.ticketModel,
			postIncidentReportModel: postIncidentReportModel,
			pirStatus: this.pirStatus
		};
	}

	redirectToPirEdit(transition, ticketId) {
		transition.abort();
		this.transitionTo('tickets.show.post-incident-report.edit', ticketId);
	}
}

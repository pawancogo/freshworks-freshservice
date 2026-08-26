import Component from '@glimmer/component';
import { task, all } from 'ember-concurrency';
import { isPresent } from '@ember/utils';
import { A } from '@ember/array';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class ModuleAmsDetailsAlertAssociationComponent extends Component {

	currentLocale;
	failureMessage = this.intl.t('fs.errors.something_went_wrong');
	alertTicketRes = '';

	@service intl;
	@service fetch;
	@service store;
	@service modal;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service('ticket-field') ticketFieldsService;

	@tracked incidentId = this.args.model.incidentId;
	//Check and remove this user as it is not being used
	@tracked user = null;
	@tracked ticketFormFields = A([]);
	@tracked showDetachConfirmation = false;

	get isDetachAlertFlagEnabled() {
		return this.currentAccount.hasTempFeature('itom_dis_alert_inc');
	}

	get isAssociated() {
		return isPresent(this.incidentId);
	}

	constructor() {
		super(...arguments);
		this.currentLocale = this.currentUser.language || this.currentAccount.language || 'en';
		if (isPresent(this.incidentId)) {
			this.fetchTicket.perform();
		}
	}

	// fetchUser task
	@(task(function* () {
		const [ticketResponse] = yield all([
			this.args.model.fetchTickets(),
			this.ticketFieldsService.fetchTicketFields(),
		])
		.catch(() => {
			this.flashMessages.danger(
				this.intl.t('fs.errors.something_went_wrong')
			);
		});
		this.alertTicket = null;
		this.ticketFormFields = this.ticketFieldsService.ticketFields;
		const ticket = ticketResponse?.ticket;
		if (ticket) {
			this.store.pushPayload({ ticket: [ticket] });
			this.alertTicket = this.store.peekRecord('ticket', ticket.id);
		}
	}).drop())
	fetchTicket;

	@(task(function* () {
		let params = {
			alerts: {
				incident_id: parseInt(this.alertTicket.id),
				incident_ref_id: this.alertTicket.stats.ticket_id,
				incident_workspace_id: this.alertTicket.workspaceId
			}
		};
		yield this.args.model.detachAlertFromIncident(params)
			.then(() => {
				this.alertTicket = null;
				this.store.pushPayload('alert', {
					alerts: [{
						id: this.args.model.id,
						incident_id: null
					}]
				});
				this.flashMessages.success(this.intl.t('fs.ams.details.incident_association.incident_disassociate_success'));
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			})
			.finally(() => {
				this.showDetachConfirmation = false;
			});
	}).drop()) detachTicket;

	@action
	onClickDetachIncident() {
		if (this.args.model.archived) return;
		this.showDetachConfirmation = true;
	}
}

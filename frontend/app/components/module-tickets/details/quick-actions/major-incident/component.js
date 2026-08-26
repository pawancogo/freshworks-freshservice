import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { alias } from 'macro-decorators';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { handlePromoteDemoteApiFailure } from 'freshservice/utils/ticket-details-util';

export default class ModuleTicketsDetailsQuickActionsMajorIncidentComponent extends Component {

	@tracked showAlert = false;
	@tracked promoteTicket = false;
	@tracked alertMessageText = '';
	@tracked modalTitle = '';
	@tracked submitText = '';

	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;
	@alias('args.model') ticketModel;

	get showMIMButtons(){
		return this.currentAccount.hasFeature('major_incident') && this.ticketModel.isActive
	}

	get showDemoteButton() {
		return this.showMIMButtons && this.ticketModel.isMajorIncident && this.canPerformAction('mi_demote');
	}

	get showPromoteButton() {
		return this.showMIMButtons && this.ticketModel.isIncident && this.canPerformAction('mi_promote'); 
  }

	get isCopilotSidebarEnabled() {
		return this.currentUser.isCopilotSidebarEnabled(this.ticketModel);
	}

	canPerformAction(ability) {
		const workspaceId = this.ticketModel.workspaceId;
		return this.currentAccount.majorIncidentEnabledWorkspaces?.some((id)=>  id === workspaceId) && this.currentUser.hasScopedAbilities([ability], this.ticketModel);	
	}

	@action
	alertMessage(alert_message, ticketTitle, submitText, isPromoted) {
		this.showAlert = true;
		this.promoteTicket = isPromoted;
		this.alertMessageText = this.intl.t(`fs.tickets.details.quick_actions.major_incident.${alert_message}`);
		this.modalTitle = this.intl.t(`fs.tickets.details.quick_actions.major_incident.${ticketTitle}`);
		this.submitText = this.intl.t(`fs.tickets.details.quick_actions.major_incident.${submitText}`);
	}

	@action
	closeModal() {
		this.showAlert = false;
	}

	@action
	promoteAction() {
		this.ticketModel.promoteToMI().then(()=>{
			this.flashMessages.success(this.intl.t('fs.tickets.details.quick_actions.major_incident.promote_success_message'));
			this.args.refreshModel();
		}).catch((errorResponse) => {
			handlePromoteDemoteApiFailure(this.flashMessages, errorResponse);
		});
		this.showAlert = false;
	}

	@action
	demoteAction() {
		this.ticketModel.demoteMI().then(()=>{
			this.flashMessages.success(this.intl.t('fs.tickets.details.quick_actions.major_incident.demote_success_message'));
			this.args.refreshModel();
		}).catch((errorResponse) => {
			handlePromoteDemoteApiFailure(this.flashMessages, errorResponse);
		});
		this.showAlert = false;
	}
}

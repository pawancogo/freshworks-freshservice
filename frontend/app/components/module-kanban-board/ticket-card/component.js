import Component from '@glimmer/component';

import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';

import { TICKET_STATUSES, OVERDUE_STATES, RESOLVED_STATES } from 'freshservice/constants/ticket';

import { getSlaStatus } from 'freshservice/utils/sla-status';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class ModuleKanbanBoardTicketCardComponent extends Component {
	@service currentUser;
	@service sortManager;
	@service intl;
	@service store;
	@service() moment;
	@service('module-fields') moduleFieldsService;

	@reads('currentUser.isRtl') isRTL;

	@tracked entity = this.args.entity;
	@extendForMSP(EXTENSION_TYPE.PARENT) showWorkspaceLogo = true;
	@extendForMSP(EXTENSION_TYPE.PARENT) showWorkspaceNameInHeader = false;

	get stateClassName() {
		let state = this.args.entity.state;
		let statusId = this.args.entity.status;

		if (RESOLVED_STATES.includes(TICKET_STATUSES[statusId])) {
			return 'ticket-card--header-due-in--resolved'
		} else if (OVERDUE_STATES.includes(state)) {
			return 'ticket-card--header-due-in--overdue'
		}
		return '';
	}

	get slaStatusValue() {
		return getSlaStatus(this.entity, this.moduleFieldsService['ticketStatusActiveChoicesIds'], this.intl, this.moment);
	}

	get stateTitle(){
		let value = this.entity.state;

		return value === 'customer_responded_overdue' ? `${this.intl.t( `fs.tickets.friendly_status.customer_responded_overdue` )} ${this.intl.t('fs.tickets.friendly_status.overdue')}` // 'Requester Responded Overdue'
			: this.intl.t(`fs.tickets.friendly_status.${value}`);
	}

	@action
	statusUpdateCallback(response){
		let currentTicket = this.store.peekRecord(
			"ticket",
			response.ticket.id
		);
		this.sortManager.columnPublicAPIs[currentTicket.status].manualDrop(currentTicket.id);
	}

	@action
	ticketCardClick(event){
		if (this.args.isCardQuickActionClick(event)) {
			// do nothing
		} else {
			this.args.onEntityCardClick(this.entity);
		}
	}
}

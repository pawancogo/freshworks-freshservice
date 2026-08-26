import Component from '@glimmer/component';

import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class ModuleTicketsTicketSummaryModelQuickActionsComponent extends Component {
	@reads('currentUser.isRtl') isRtl;
	@service('module-fields') moduleFieldsService;
	@service currentUser;
	@service intl;

	workspaceLabel = this.intl.t('fs.common.workspace');
	contactLabel = this.intl.t('fs.modules.Requester');
	requester = this.args.ticketData?.requester ?? {};
	@extendForMSP(EXTENSION_TYPE.PARENT) showWorkspaceAndContactDetails = false;

	get hasEditCurrentTicketPermission() {
		return this.currentUser.hasScopedAbilities(['edit_ticket_properties'], this.args.ticketData) && !this.args.disableEdit;
	}

	get statusLabel() {
		return this.moduleFieldsService.getModuleFieldLabel('status', 'ticket');
	}

	get priorityLabel() {
		return this.moduleFieldsService.getModuleFieldLabel('priority', 'ticket');
	}

	get isUnresolved() {
		return (!this.args.ticketData.isResolved && !this.args.ticketData.isClosed);
	}

	get dateLabel() {
		return this.isUnresolved ? this.intl.t('fs.common.created_date') : this.intl.t('fs.common.resolved_date');
	}

	get dateBasedOnStatus() {
		return this.isUnresolved ? this.args.ticketData.createdAt : this.args.ticketData.stats?.resolved_at;
	}
}

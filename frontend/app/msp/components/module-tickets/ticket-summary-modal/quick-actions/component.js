import QuickActionsComponent from 'freshservice/components/module-tickets/ticket-summary-modal/quick-actions/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MSPQuickActionsComponent extends QuickActionsComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD) showWorkspaceAndContactDetails = this.args.sourceLocation === 'ticketKanbanBoard';
}

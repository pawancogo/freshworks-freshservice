import TicketCard from 'freshservice/components/module-kanban-board/ticket-card/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MSPTicketCard extends TicketCard {
	@extendForMSP(EXTENSION_TYPE.CHILD) showWorkspaceLogo = false;
	@extendForMSP(EXTENSION_TYPE.CHILD) showWorkspaceNameInHeader = true;
}

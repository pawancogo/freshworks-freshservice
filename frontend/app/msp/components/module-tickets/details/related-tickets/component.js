import ModuleTicketDetailsRelatedTicketsComponent from 'freshservice/components/module-tickets/details/related-tickets/component';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';
import { action } from '@ember/object';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MSPModuleTicketDetailsRelatedTicketsComponent extends ModuleTicketDetailsRelatedTicketsComponent {
	constructor() {
		super(...arguments);
		this.shouldShowIncidentFormAsDefault = !this.currentAccount.hasFeature('service_catalog');
		// MSP-specific: Set workspace filter to default workspace ID for child tickets
		this.srWorkspaceFilter = {
			workspace: this.defaultWsIdForChildTicket
		};
	}

	// this is used to return the default selected ws id for child forms
	@computed('ticketModel.workspaceId')
	get defaultWsIdForChildTicket() {
		return this.ticketModel?.workspaceId
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get showSwitcher() {
		return this.newChild && this.currentAccount.hasFeature('service_catalog');
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get showWorkspaceFilter() {
		return false;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	@action
	async resetChildAddModal() {
		// Call parent class method first
		await super.resetChildAddModal();
		
		// MSP-specific: Set workspace filter to default workspace ID for child tickets
		this.srWorkspaceFilter = {
			workspace: this.defaultWsIdForChildTicket
		};
	}
}

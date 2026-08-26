import LinkedModuleComponent from 'freshservice/Class/components/tcpr/module-linked-associations';

/**
 * This component is used to list all the associated tickets for the passed TCPR model
 */
export default class AppComponentsLinkedProblemComponent extends LinkedModuleComponent {
	constructor() {
		const options = {
			associatedModuleAction: 'fetchTickets',
			moduleName: 'ticket'
		};
		super(options, ...arguments);
		this.fetchAssociatedItems.perform();
	}
}

import TCPRListComponent from 'freshservice/Class/components/tcpr/list';

import { MODULE_CONFIG } from 'freshservice/constants/employees/offboarding/module-config';
import { TABLE_CONFIG } from 'freshservice/constants/employees/table-config';

export default class OffboardingRequestsList extends TCPRListComponent {
	canPerformBulkActions = true;

	constructor() {
		const opts = {
			moduleConfig: MODULE_CONFIG,
			tableConfig: TABLE_CONFIG,
			abilities: {},
			options: {}	// mandatory param in parent constructor.
		};

		super(opts, ...arguments);
	}

	get changeFormAttributes() {
		// To make the form listen to the changes made in the text input 'Parent Ticket Id'
		return ['ticket_id'];
	}

}

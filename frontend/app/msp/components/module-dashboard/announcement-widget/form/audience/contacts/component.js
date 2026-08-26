import Component from '@glimmer/component';
import { reads } from 'macro-decorators';

import { AUDIENCE_STRINGS } from 'freshservice/constants/dashboard/announcement-widget';


export default class MSPAnnouncementAudienceComponent extends Component {
	@reads('args.fieldOptions.specificClientsSchema') specificClientsSchema;
	@reads('args.model') model;
	@reads('args.model.requesters') requesters;

	specificClients = AUDIENCE_STRINGS.SPECIFIC_CLIENTS;
	contactGroups = AUDIENCE_STRINGS.GROUPS;

	constructor() {
		super(...arguments);
		this.setSelectedOptionsForSpecificClients();
	}

	setSelectedOptionsForSpecificClients() {
		if(!this.model.isNew) {
			// set selected options for specific clients in edit form
			this.specificClientsSchema.fieldOptions.selectedOptions = this.model.visibleToWorkspaces;
		}
	}

	get isContactGroupsFieldHidden() {
		return this.requesters !== AUDIENCE_STRINGS.GROUPS;
	}

	get canShowSpecificClientsField() {
		return this.requesters === AUDIENCE_STRINGS.SPECIFIC_CLIENTS;
	}
}


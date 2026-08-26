import Component from '@glimmer/component';

import { inject as service } from '@ember/service';

import ENV from 'freshservice/config/environment';

export default class UiComponentsCommonModuleNewFormAddNewRequesterLinkComponent extends Component {
	@service marketplaceAdapter;
	@service currentAccount

	addNewRequesterLinkTranslationPath = ENV.APP.mspEnabled ? 'fs.tickets.add_new_contact_link' : 'fs.tickets.add_new_requester_link';
	
	get hdeAddNewRequesterBtn() {
		return this.marketplaceAdapter.interfaceFormProperties.newTicket['addRequester-hidden'] || 
					this.currentAccount.hasTempFeature('agent_cannot_add_requester');
	}

	get mkpDisableAddNewRequesterBtn() {
		return this.marketplaceAdapter.interfaceFormProperties.newTicket['addRequester-editable'] == false;
	}
}

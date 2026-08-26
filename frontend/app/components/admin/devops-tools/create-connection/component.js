import Component from '@glimmer/component';
import { action } from "@ember/object";
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { createConnectionTabs } from 'freshservice/constants/devops';

export default class AdminDevopsCreateConnectionComponent extends Component {
    @service intl;
    @service currentAccount;
    @service devops;

    selectedDevopsApp = this.devops?.selectedDevopsApp;
    @tracked activeTabIndex = 0;
    tabs = createConnectionTabs(this.currentAccount, this.intl, this.selectedDevopsApp.name, this.args.isEditAction);

	/**
	 * Navigate to the Create Connection Step
	 * @param {*} credentialModel 
	 */
	@action
	goToCreateConnectionTab(credentialModel) {
		if (credentialModel) {
			// Set the 'credentialsStoreId' & 'connectionName' in the modelSchema
			this.args.modelSchema.set('credentialsStoreId', credentialModel);
			// Prefill the connection name with credential name in add flow only
			!this.args.isEditAction && this.args.modelSchema.set('connectionName', credentialModel.name);
		}
		// Increment the activeTabIndex to navigate to the next tab
		this.activeTabIndex += 1;
	}
}

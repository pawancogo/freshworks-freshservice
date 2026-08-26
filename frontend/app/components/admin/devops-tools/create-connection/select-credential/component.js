import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { buildValidations } from 'ember-cp-validations';
import { task } from 'ember-concurrency';
import { existingCredentialFormValidationSchema, addCredentialRadioOptions } from 'freshservice/constants/devops';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { inject as service } from '@ember/service';

export default class AdminDevopsSelectCredentialComponent extends Component {
	@service currentAccount;
	@service intl;
    
	@tracked isNewCredential = this.args.isEditAction ? false : true;
	defaultValidation = existingCredentialFormValidationSchema();
	addCredentialRadioOptions = addCredentialRadioOptions(this.intl);

	@task(function* (model) {
        //model has validation based on app (eg. host_name in JIRA, org_name in Azure)
        model.reopen(buildValidations(this.defaultValidation));
        const { validations } = yield model.validate();
        if (validations.isValid) {
            this.args.goToCreateConnectionTab(model.credentialsStoreId);
        }
    }).drop() verifyAndGoToCreateConnectionTab;


	get getViewCredentialUrl() {
		let workspaceId = this.currentAccount.isSingleWsMode ? PRIMARY_WORKSPACE_DISPLAY_ID : GLOBAL_WORKSPACE_DISPLAY_ID;
		return `/ws/${workspaceId}/admin/credentials`;
	}
}


import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { set } from "@ember/object";
import { fetchCredentialFormfields, formValidationSchema, MKP_DEVOPS_MAPPING } from 'freshservice/constants/devops';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { buildValidations } from 'ember-cp-validations';

export default class AdminDevopsAddCredentialsComponent extends Component {
    @service intl;
    @service store;
    @service router;
    @service flashMessages;
    @service devops;

    @tracked modelSchema = this.store.createRecord('credential', {
        appName: this.selectedDevopsApp?.name,
        credentialType: MKP_DEVOPS_MAPPING[this.selectedDevopsApp.name]?.credential_type
    });
    @tracked credentialFields;


    selectedDevopsApp = this.devops?.selectedDevopsApp;
    defaultValidation = formValidationSchema('credential', this.selectedDevopsApp?.name);

    constructor() {
        super(...arguments);
        let credentialFieldsSchema = fetchCredentialFormfields(this.selectedDevopsApp.name, this.intl);
        let credentialAppField = credentialFieldsSchema.fields.find(field => field.name  === 'appName');
        set(credentialAppField, 'getChoices', [this.selectedDevopsApp]);
        this.credentialFields = credentialFieldsSchema;
    }

    get formSchema () {
        return this.credentialFields;
    }

    get disableSubmit() {
        return this.handleSubmit.isRunning;
    }

    @task(function* (model) {
        //model has validation based on app (eg. host_name in JIRA, org_name in Azure)
        model.reopen(buildValidations(this.defaultValidation));
        const { validations } = yield model.validate();
        if (validations.isValid) {
            
            yield model.save().then((res) => {
                this.flashMessages.success(this.intl.t('fs.devops.credentials.success'));
                this.args.goToCreateConnectionTab(res);
            }).catch((err) => {
                let errorCode = err?.errors?.[0]?.detail?.code;
                let errMsg;
                if(errorCode === 'invalid_value') {
                    errMsg = this.intl.t('fs.validation.invalid_value', {property: err.errors[0].field});
                } else if(errorCode === 'duplicate_value') {
                    errMsg = this.intl.t('fs.devops.credentials.duplicate_value');
                } else {
                    errMsg = this.intl.t('fs.errors.something_went_wrong');
                }
                this.flashMessages.danger(errMsg);
            });
        }
    }).drop() handleSubmit;

}
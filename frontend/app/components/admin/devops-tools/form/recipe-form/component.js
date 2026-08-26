//glimmer components
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

//ember addons
import { set, action } from "@ember/object";
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

//constants
import { API_URLS, ERROR_CODES } from 'freshservice/constants/devops'
import { TOAST_MESSAGES } from 'freshservice/constants/workspace/common';

const RECIPE_TEMPLATE_ID = 'recipeTemplateId';

export default class AdminDevopsRecipeFormComponent extends Component {
    //services
    @service intl;
    @service fetch;
    @service flashMessages;

    //tracked variables
    @tracked showErrorMsgBanner = false;
    @tracked duplicateField;
    @tracked dynamicFields = [];

    //static variables
    fieldOptions = {
        suffixValue: this.intl.t('fs.devops.form.field_hint')
    }
    fieldManagerUrl = API_URLS.FIELD_MANAGER_URL;

    //getter methods
    get saveBtnText() {
        return (this.dynamicFields.length || this.showErrorMsgBanner) ? this.intl.t('fs.devops.form.field_create_btn') : this.args.confirmButtonText;
    }

    get disableSaveBtn() {
        return this.args.disabled || this.showErrorMsgBanner;
    }

    //actions
    @action
    async onFieldChange(model, property, value, propertyObj) {
        set(model, property, value);

        if (property === RECIPE_TEMPLATE_ID) {
            this.showErrorMsgBanner = false;
            let selectedObj = propertyObj?.options?.findBy('id', value);
            model.name = selectedObj ? selectedObj.title : '';
            model.description = selectedObj ? selectedObj.description : '';
            if(selectedObj?.custom_field_template_key?.length) {
                let uniqueTemplateKey = selectedObj.custom_field_template_key.join(',');
                await this.fetch.request(`${API_URLS.CHECK_MISSING_FIELDS}${uniqueTemplateKey}`).then((fields) => {
                    this.dynamicFields = fields;
                }).catch(() => {
                    this.dynamicFields = [];
                });
            } else {
                this.dynamicFields = [];
            }
        }
    }

    @(task(function*() {
        if(this.dynamicFields.length) {
            yield this.fetch.request(`${API_URLS.CREATE_NEW_FIELD}`, {
                method: 'POST',
                body: {
                    fields: this.dynamicFields
                }
            }).then(async() => {
                await this.args.handleSubmit();
            }).catch((err) => {
                let errorCode = err?.errors?.[0].code;
                this.dynamicFields = [];
                if(errorCode === ERROR_CODES.DUPLICATE_FIELD || errorCode === ERROR_CODES.REACHED_MAX_LIMIT) {
                    this.showErrorMsgBanner = true;
                    this.duplicateField = '';
                    if(errorCode === ERROR_CODES.DUPLICATE_FIELD) {
                        this.duplicateField = err.errors[0].field;
                    }
                } else {
                    this.flashMessages.danger(this.intl.t(TOAST_MESSAGES.GENERIC_ERROR));
                }
            });
        } else {
            yield this.args.handleSubmit();
        }
    }).drop()) recipeFormSubmit;
}

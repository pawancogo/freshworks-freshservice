import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { singularize } from 'ember-inflector';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { isPresent } from '@ember/utils';
import { buildValidations } from 'ember-cp-validations';

import { fetchFormFields, formValidationSchema, DEVOPS_TOOLS, HELP_VIDEOS, DEVOPS_APPS } from 'freshservice/constants/devops';

const RECIPE_MAX_LIMIT = 20;
const CONNECTION_MAX_LIMIT = 10;

const CREATE_NEW_ENTITY = 'create-new-entity';
const NEW_ENTITY_BTN = 'new-entity-btn'

export default class AdminDevopsCommonComponent extends Component {
    @service intl;
    @service store;
    @service currentAccount;
    @service fetch;
    @service router;
    @service flashMessages;

    installedApplication = this.args.app || {};
    selectedItem = this.args.selectedItem;
    defaultValidation = formValidationSchema(this.selectedItem, this.installedApplication.name);

    @tracked model = [];
    @tracked isFormModalOpen = false;
    @tracked entity = this.intl.t(`fs.devops.${this.currentItem}`);
    @tracked entityInLowerCase = this.entity.toLowerCase();
    @tracked modelSchema;
    @tracked isEditAction;
    @tracked modalTriggerId;
    @tracked formSchema = fetchFormFields(this.currentAccount, this.intl, this.installedApplication.name, this.selectedItem);
    @tracked showDeleteModalPopup = false;
    @tracked recipesTemplateFieldChoices;
    devopsTools = DEVOPS_TOOLS;
    maxRecipeLimit = RECIPE_MAX_LIMIT;

    @tracked isImportModelOpen = false;
    @tracked isExportModelOpen = false;

    constructor() {
        super(...arguments);
        this.selectedTabRecords.perform();
    }

    get showLoader() {
        return this.selectedTabRecords.isRunning;
    }

    get isAzureApp() {
        return this.installedApplication.name === DEVOPS_APPS.AZURE;
    }

    get helpVideos() {
        const helpVideos =  HELP_VIDEOS[this.currentItem];
        if(this.currentItem === DEVOPS_TOOLS.CONNECTION && !this.isAzureApp) {
            // Filter out the "How to setup" video for non-Azure apps,
            // since setup videos are currently only available for Azure apps.
            return helpVideos.filter(video => video.title !== 'fs.devops.detail.how_to_setup');
        }
        return helpVideos;
    }

    get disableSubmit () {
        return this.handleSubmit.isRunning;
    }

    get showLandingPageDemoVideo() {
        return (this.isAzureApp && this.currentItem === DEVOPS_TOOLS.CONNECTION) || this.currentItem === DEVOPS_TOOLS.RECIPE;
    }

    get currentItem() {
        return singularize(this.selectedItem);
    }

    get disableCreate() {
        return (
            (this.currentItem === DEVOPS_TOOLS.RECIPE && this.model.length >= RECIPE_MAX_LIMIT) || 
            (this.currentItem === DEVOPS_TOOLS.CONNECTION && this.model.length >= CONNECTION_MAX_LIMIT)
        );
    }

    redirectToRecipeTab() {
        this.router.transitionTo('admin.devops_tools.show.recipe', { id: this.installedApplication.id });
    }

    get createEntityBtnText() {
        return this.intl.t('fs.devops.new_entity_revised', { entity: this.entity.toLowerCase() });
    }

    get appInfoEntityText() {
         return this.intl.t(this.args.emptyStateInfo.hintMsg, { app_name: this.installedApplication.label });
    }

    get maxLimitEntityTooltipText() {
        if (this.currentItem === DEVOPS_TOOLS.RECIPE) {
            return this.intl.t('fs.devops.reached_max_recipe', { limit: RECIPE_MAX_LIMIT });
        } else {
            return this.intl.t('fs.devops.reached_max');
        }
    }

    @task(function* (model) {
        if(model?.hasDirtyAttributes) {
            this.modelSchema = model;
            //model has validation based on app (eg. host_name in JIRA, org_name in Azure)
            model.reopen(buildValidations(this.defaultValidation));
            const { validations } = yield model.validate();
            let editForm = isPresent(model.id);
            if (validations.isValid) {
                yield model.save({
                    adapterOptions: {
                        installedApplicationId: this.installedApplication.id
                    }
                }).then((res) => {
                    this.model = this.store.peekAll(this.currentItem);
                    //Block for New connection
                    if(this.currentItem === DEVOPS_TOOLS.CONNECTION && !editForm) {
                        let messageList  = [
                            {
                                text: this.intl.t('fs.devops.connection_create')
                            },
                            {
                                link: {
                                    text: this.intl.t('fs.devops.recipes'),
                                    action: this.redirectToRecipeTab.bind(this)
                                }
                            }
                        ]
                        this.flashMessages.success(null, { messages: messageList });
                        this.args.disableTab(false);
                    } else {
                        //Block for Edit connection and New Recipe
                        let typeOfForm = editForm ? 'edit': 'create';
                        this.flashMessages.success(this.intl.t(`fs.devops.${this.currentItem}_${typeOfForm}`));
                        if(this.currentItem === DEVOPS_TOOLS.RECIPE) {
                            this.router.transitionTo('admin.devops_tools.show.edit', { id: this.installedApplication.id, recipe_id: res.id });
                        }
                    }
                    this.isFormModalOpen = false;
                    document.getElementById(`${this.modalTriggerId}`)?.focus();
                }).catch((err) => {
                    let errorCode = err?.errors?.[0]?.detail?.code;
                    this.flashMessages.danger(this.intl.t(errorCode ?  `fs.devops.exceptions.${errorCode}`: 'fs.errors.something_went_wrong'));
                });
            }
        }
    }).drop() handleSubmit;

    @task(function* () {
        this.model = yield this.store.query(this.currentItem, { installed_application_id: this.installedApplication.id })
        if(this.currentItem === DEVOPS_TOOLS.CONNECTION && !this.model.length) {
            this.args.disableTab(true);
        }
        if(this.router.currentRoute?.queryParams?.create) {
            const modalTriggerId = this.model.length ? CREATE_NEW_ENTITY: NEW_ENTITY_BTN;
            this.createRecord.perform(null, modalTriggerId);
            // To avoid opening modal on each tab selection once after opening connection creation modal from landing page
            this.router.replaceWith('admin.devops_tools.show', this.installedApplication.id, { queryParams: { create: null } });
        }
    }) selectedTabRecords;

    @task(function* (model, event) {
        this.modalTriggerId = event.currentTarget.id;
        this.isEditAction = true;
        this.modelSchema = model;
        this.isFormModalOpen = true;
        let credentialId = typeof model.credentialsStoreId === 'object' ? model.credentialsStoreId.id : model.credentialsStoreId;
        let credentialData = this.store.peekRecord('credential', credentialId);
        if(!credentialData) {
            credentialData = yield this.store.findRecord('credential', credentialId).catch(() => {
                this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
            });
        }
        this.modelSchema.credentialsStoreId = credentialData;
    }).drop() editRecord;

    discardModel() {
        this.modelSchema?.id === null ? this.modelSchema.unloadRecord() : this.modelSchema.rollbackAttributes();
    }

    @action
    closeAction() {
        this.discardModel();
        this.isFormModalOpen = false;
    }

    async assignDropdownChoices() {
        if(this.currentItem === DEVOPS_TOOLS.RECIPE) {
            this.recipesTemplateFieldChoices = await this.fetch.request(`devops-platform/recipes/recipe-templates/${this.installedApplication.application_id}`, {
                method: 'GET'
            }).catch((err) => {
                let errorCode = err?.errors?.code;
                this.flashMessages.danger(this.intl.t(errorCode ?  `fs.devops.exceptions.${errorCode}`: 'fs.errors.something_went_wrong'));
            });
  
            let recipesTemplateField = this.formSchema.fields.find(field => field.name === 'recipe_template_id');
            set(recipesTemplateField, 'getChoices', this.recipesTemplateFieldChoices);
        }
    }

    @task(function* (event, modalTriggerId) {
        this.modalTriggerId = event?.currentTarget?.id || modalTriggerId;
        this.isEditAction = false;
        yield this.assignDropdownChoices();
        this.modelSchema = this.store.createRecord(this.currentItem, {
            installedApplicationId: this.installedApplication.id
        })
        this.isFormModalOpen = true;
    }) createRecord;

    @action
    showDeleteModal(model, event) {
        this.modelSchema = model;
        this.modalTriggerId = event.currentTarget.id;
        this.showDeleteModalPopup = true;
    }

    @action
    deleteRecord() {
        this.modelSchema.destroyRecord({
            adapterOptions: {
                installedApplicationId: this.installedApplication.id
            }
        }).then(() => {
            this.flashMessages.success(this.intl.t(`fs.devops.item_delete`, { entity : this.entity}));
        }).catch((err) => {
            let errorCode = err?.errors?.[0]?.detail?.code;
            this.flashMessages.danger(this.intl.t(errorCode ?  `fs.devops.exceptions.${errorCode}`: 'fs.errors.something_went_wrong'));
        });
        this.showDeleteModalPopup = false;
    }

    @task(function* (model, item) {
        model.running = item;
        set(model, "disabled", true);
        yield model.save({
            adapterOptions: {
                toggle: item,
                installedApplicationId: this.installedApplication.id
            }
        }).then(val => {
            let status = val.running ? 'start' : 'stop';
            this.flashMessages.success(this.intl.t(`fs.devops.recipe_${status}`));
        }).catch((err) => {
            let errorCode = err?.errors?.[0]?.code || err?.errors?.[0]?.detail?.code;
            this.flashMessages.danger(this.intl.t(errorCode ?  `fs.devops.exceptions.${errorCode}`: 'fs.errors.something_went_wrong'));
            model.rollbackAttributes();
        });
        set(model, "disabled", false);
    }).drop() toggleRecipe;

    @action
    hideExportRecipe() {
      this.isExportModelOpen = false;
    }

    @action
    showExportRecipe () {
      this.isExportModelOpen = true;
    }

    @action
    hideImportRecipe() {
      this.isImportModelOpen = false;
    }

    @action
    showImportRecipe () {
      this.isImportModelOpen = true;
    }
}

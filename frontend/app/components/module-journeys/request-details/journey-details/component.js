import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { run } from '@ember/runloop';
import { htmlSafe } from '@ember/template';
import { dasherize } from '@ember/string';
import { focusOnErrorField } from 'freshservice/utils/form-field-utils/common';
import { JOURNEY_ENTITY_STATUS_MAP } from 'freshservice/constants/module-journeys';

const MODULE_NAME = 'journey';
const FORM_KEY = 'initiatorData';

export default class JourneyDetailsComponent extends Component {
  @service store;
  @service dynamicForm;
  @service flashMessages;
  @service intl;
  @service router;
  @service currentUser;
  @service fetch;
  @service('journey-request') journeyRequestService;
  @service exceptionHandler;

  @tracked formSchema;
  @tracked showErrors;
  @tracked journeyRequest;

  @reads('args.journeyRequestData') journeyRequestData;
  @reads('args.meta.can_update_initiator_form') canUpdateInitiatorFormSetting;

  initiatorFormConfig;

  constructor() {
    super(...arguments);
    this.initializeData();
    this.prepareFormConfigAndSchema.perform();
  }

  get canEditInitiatorForm() {
    return this.journeyRequestService.canEditRequest && this.canUpdateInitiatorFormSetting && this.journeyRequest.status === JOURNEY_ENTITY_STATUS_MAP.in_progress;
  }

  get disableUpdateButton() {
    if (this.formSubmit.isRunning || this.journeyRequest.isAttachmentProcessing){
      return true;
    }

    return !this.journeyRequest.isFormDataChanged;
  }

  get isDataLoading() {
    return this.prepareFormConfigAndSchema.isRunning || this.prepareFormSchema.isRunning;
  }

  initializeData() {
    this.formSchema = {};
    this.showErrors = false;
    this.journeyRequest = this.args.journeyRequest;
  }

  @action
  formFieldChange(model, propertyName, value) {
    if (!this.journeyRequest.isFormDataChanged && model.get(propertyName) != value) {
      this.journeyRequest.isFormDataChanged = true;
    }

    this.dynamicForm.updateFieldValue({
      model,
      propertyName,
      value,
      formId: this.initiatorFormConfig.form_id,
      formKey: FORM_KEY,
      isEdit: this.canEditInitiatorForm
    });
  }

  @(task(function* () {
    const schema = yield this.dynamicForm.getSchema({
      form: this.initiatorFormConfig,
      model: this.journeyRequest,
      formKey: FORM_KEY,
      module: MODULE_NAME,
      forEdit: true,
      canEdit: this.canEditInitiatorForm,
      data: this.journeyRequestData?.initiator_data?.custom_fields
    });

    return {
      formOptions: {
        "reApplyValidations": true,
        "formId": "journey-initiator-form",
        "allowRenderLikeSIC": false
      },
      fields: schema.fieldsSchema
    }
  }).restartable()) prepareFormSchema;

  @(task(function* () {
    try {
      let journeyResponse = yield this.fetch.request(`journeys/requests/config/${this.journeyRequest.journeyConfigId}/form`, null, '', 'journey');

      this.store.pushPayload({ 'journey': journeyResponse.response_data });
      const journey = this.store.peekRecord('journey', journeyResponse.response_data.id);
      this.initiatorFormConfig = journey.initiatorConfig.form;
      this.formSchema = yield this.prepareFormSchema.perform();
    } catch (err) {
      this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
      this.exceptionHandler.handleException(err);
    }
  }).restartable()) prepareFormConfigAndSchema;

  @(task(function* (journeyRequest) {
    let { validations } = yield journeyRequest.validate();
    if (validations.isValid) {
      this.showErrors = false;

      const serializedData = this.journeyRequest.serialize();
      const payload = {
        initiator_data: serializedData.initiator_data
      }

      yield this.fetch.request(`journeys/requests/${this.journeyRequest.displayId}`, {
          method: 'PATCH',
          body: payload
        }, '', 'journey')
        .then(() => {
          this.journeyRequest.isFormDataChanged = false;
          this.flashMessages.success(this.intl.t('fs.journeys.journey_requests.initiator_form_update_msg'));
        })
        .catch(err => {
          this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(err);
          this.exceptionHandler.handleException(err);
        });
    } else {
      this.showErrors = true;
      run.later(() => focusOnErrorField(document.querySelector('.initiator-form'), undefined, 180));
    }
  }).drop()) formSubmit;

  willDestroy() {
    super.willDestroy(...arguments);
    const customFieldsFragmentName = `${MODULE_NAME}-${dasherize(FORM_KEY)}-${this.initiatorFormConfig?.form_id}`;
    this.journeyRequest.rollbackAttributes();
    this.store.unloadAll(customFieldsFragmentName);
    this.store.unloadAll('formserv-custom-field');
  }
}

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { run } from '@ember/runloop';
import { htmlSafe } from '@ember/template';
import { dasherize } from '@ember/string';
import { focusOnErrorField } from 'freshservice/utils/form-field-utils/common';
import { JOURNEY_ENTITY_STATUS_MAP, JOURNEY_REQUEST_ACTIVITY_PERMISSION_MAP as PERMISSION_MAP } from 'freshservice/constants/module-journeys';

const MODULE_NAME = 'journey';
const FORM_KEY = 'data.formData';
const FORM_ID = "journey-activity-form";
const COMPLETED_TASK_STATUS = 3;
const SINGLE_SELECT_LOOKUP_FIELD_TYPE = 501;
const MULTI_SELECT_LOOKUP_FIELD_TYPE = 502;

export default class FormEntityComponent extends Component {
  @service store;
  @service dynamicForm;
  @service flashMessages;
  @service intl;
  @service router;
  @service currentUser;
  @service fetch;
  @service exceptionHandler;
  @service('journey-request') journeyRequestService;

  @tracked formSchema;
  @tracked showErrors;
  @tracked activityFormData;

  @reads('args.activity') activity;
  @reads('args.meta') meta;
  @reads('args.journeyRequest') journeyRequest;
  @reads('args.taskFormConfig') taskFormConfig;

  taskFormEl;

  constructor() {
    super(...arguments);
    this.initializeData();
    this.prepareFormDataAndSchema.perform();
  }

  get isDataLoading() {
    return this.prepareFormDataAndSchema.isRunning || this.prepareFormSchema.isRunning;
  }

  get canUpdate() {
    return this.meta?.permissions?.includes(PERMISSION_MAP.can_update);
  }

  get canEdit() {
    if (!this.journeyRequestService.canEditRequest || !this.canUpdate)
      return false;
    
    return this.journeyRequest.status === JOURNEY_ENTITY_STATUS_MAP.in_progress || 
    (this.journeyRequest.status === JOURNEY_ENTITY_STATUS_MAP.completed && this.activity.status === JOURNEY_ENTITY_STATUS_MAP.in_progress);
  }

  get disableUpdateButton() {
    if (this.formSubmit.isRunning || this.activity.isAttachmentProcessing) {
      return true;
    }

    return !this.activity.isFormDataChanged;
  }

  initializeData() {
    this.formSchema = {};
    this.showErrors = false;
    this.activityFormData = {};
  }

  @action
  formFieldChange(model, propertyName, value) {
    if (!this.activity.isFormDataChanged && model.get(propertyName) != value) {
      this.activity.isFormDataChanged = true;
    }

    this.dynamicForm.updateFieldValue({
      model,
      propertyName,
      value,
      formId: this.taskFormConfig.form_id,
      formKey: FORM_KEY,
      isEdit: this.canEdit
    });
  }

  @(task(function* () {
    const schema = yield this.dynamicForm.getSchema({
      form: this.taskFormConfig,
      model: this.activity,
      formKey: FORM_KEY,
      module: MODULE_NAME,
      forEdit: true,
      canEdit: this.canEdit,
      data: this.activityFormData.custom_fields
    });

    return {
      formOptions: {
        "reApplyValidations": true,
        "formId": FORM_ID
      },
      fields: schema.fieldsSchema
    }
  }).restartable()) prepareFormSchema;

  @(task(function* () {
    try {
      const taskData = yield this.fetch.request(`employee_journeys/tasks/${this.activity.data?.displayId}`);
      const formattedTaskData = this.formatFormData(this.taskFormConfig, taskData);
      this.activityFormData.custom_fields = formattedTaskData.it_task?.custom_fields;

      this.formSchema = yield this.prepareFormSchema.perform();
    } catch (e) {
      this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(e);  
      this.exceptionHandler.handleException(e);
    }
  }).restartable()) prepareFormDataAndSchema;

  formatFormData(formConfig, formData) {
    const fieldMap = this.generateFieldMap(formConfig);
    const customFields = formData?.it_task?.custom_fields;
    if (!customFields) return formData;

    Object.entries(customFields).forEach(([fieldName, value]) => {
      const type = fieldMap[fieldName]?.type;
      if (type === SINGLE_SELECT_LOOKUP_FIELD_TYPE && value) {
        customFields[fieldName] = {
          id: value.id,
          name: value.value
        };
      } else if (type === MULTI_SELECT_LOOKUP_FIELD_TYPE && Array.isArray(value) && value.length > 0) {
        customFields[fieldName] = value.map(entry => ({
          id: entry.id,
          name: entry.value
        }));
      }
    });

    return formData;
  }

  generateFieldMap(formConfig) {
    const fieldMap = {};

    const extractFields = (fields = []) => {
      fields.forEach(field => {
        fieldMap[field.name] = field;
        if (Array.isArray(field.fields) && field.fields.length > 0) {
          extractFields(field.fields);
        }
      });
    };

    extractFields(formConfig?.fields);

    return fieldMap;
  }

  @(task(function* (activity) {
    let { validations } = yield activity.validate();
    if (validations.isValid) {
      this.showErrors = false;
      const serializedData = activity.serialize();

      const options = {
        method: 'PUT',
        body: { it_task: { status: COMPLETED_TASK_STATUS, custom_fields: serializedData.data?.form_data?.customFields } } // TODO: status is being sent from FE temporarily based on BE requirement
      };

      try {
        yield this.fetch.request(`employee_journeys/tasks/${this.activity.data?.displayId}`, options);

        this.activity.isFormDataChanged = false;
        this.flashMessages.success(htmlSafe(this.intl.t('fs.journeys.journey_requests.activities.form_update_success_msg', { task_title: this.activity.data?.title })));
        this.args.postMessageToReact?.({ status: JOURNEY_ENTITY_STATUS_MAP.completed });
        this.args.handleBackBtnClick?.();
      } catch (e) {
        this.journeyRequestService.redirectToDashboardIfFeatureIsRemoved.perform(e);
        this.exceptionHandler.handleException(e);
      }
    } else {
      this.showErrors = true;
      run.later(() => focusOnErrorField(this.taskFormEl, undefined, 180));
    }
  }).drop()) formSubmit;

  @action
  captureFormElement(element) {
    this.taskFormEl = element;
  }

  willDestroy() {
    if (!(this.activity?.isDestroyed || this.activity?.isDestroying)) {
      this.activity.isFormDataChanged = false;
      this.activity.inProgressAttachmentCount = 0;
    }
    const customFieldsFragmentName = `${MODULE_NAME}-${dasherize(FORM_KEY)}-${this.taskFormConfig?.id}`;
    this.store.unloadAll('formserv-custom-field');
    this.store.unloadAll(customFieldsFragmentName);
  }
}

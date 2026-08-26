import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { action, setProperties, computed } from '@ember/object';
import { task } from 'ember-concurrency';
import { validator, buildValidations } from 'ember-cp-validations';

/**
 * PostIncidentReportTemplatesCreateModalComponent is responsible for choosing either
 * upload document or create from scratch option for PIR Custom template.
 *
 * @class PostIncidentReportTemplatesCreateModalComponent
 * @extends Component
 * @param {Object} store - Service to access ember models.
 * @param {Object} intl - Service for internationalization.
 * @param {Object} router - Service for router to do transition between ember routes
 */

const FILE_SIZE_LIMIT = 10;

export default class PostIncidentReportTemplatesCreateModalComponent extends Component {

	@service store;
	@service intl;
	@service router;
	@service flashMessages;
	@service('post-incident-report-templates') pirTemplatesService;
	@service('sockets.pir-template-rts') pirTemplateRts;
  @service currentAccount;

	@tracked model;
  @tracked showError;
  @tracked validations;
  @tracked attachmentUploadOnProgress = false;

  get formScope() {
		return { showErrorMessage: this.showError };
	}

  get allowUpload() {
    return !this.attachmentUploadOnProgress && this.model.attachments.length < 1;
  }

  /**
   * Multiplying by 1024 * 1024 to get the value in MB (10 MB)
   */
  get fileSizeLimit() {
    return FILE_SIZE_LIMIT * 1024 * 1024;
  }

  get limitInfo() {
    return FILE_SIZE_LIMIT;
  }

  get fieldState() {
    return {
      inValid: this.showError && this.model.validations?.attrs.attachments?.isInvalid,
      required: true,
      editable: this.allowUpload
    };
  }

	get linkToDownload() {
    const modelName = 'post-incident-report-template';
    const adapter = this.store.adapterFor(modelName);
		return `${adapter.buildURL(modelName, null, {}, 'findAll')}/download-sample-file`;
	}

  /**
  * Task to upload source template attachment
  */
	@(task(function* () {
		try {
      const channelName = this.pirTemplateRts.getChannelName();
      const ti = this.pirTemplateRts.getTracerIndex();

      const attachment = {
        id: this.model.attachments.firstObject?.id,
        channel_name: channelName,
        ti,
      }
      yield this.model.uploadCustomTemplate({ attachment });
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	uploadTemplateAttachment;

	constructor() {
    super(...arguments);

    // Creating record for PIR template
    this.model = this.store.createRecord('post-incident-report-template');

    // Assigning temporary params for model
    setProperties(this.model, {
      isUpload: true,
      attachments: A([])
    });

    this.model.reopen(buildValidations({
			attachments: [
				validator(function (attachments) {
					return attachments.length === 1 &&
					!(attachments.firstObject?.failed || attachments.firstObject?.limitError);
				},
				{
					disabled: computed.not('model.isUpload'),
					dependentKeys: ['model.isUpload', 'model.attachments.[]', 'model.attachments.@each.limitError', 'model.attachments.@each.failed']
				})
      ]
    }));

    // Initializes the RTS connection for the PIR template.
    this.pirTemplateRts.initializeRTSConnection();
  }

  /**
   * Push file Object to the attachments array in model.
   * @param {FileList} files 
   */
  @action
  onFileSelected(files) {
    if(this.model.attachments.length < 1) {
      const file = files[0];
      this.model.attachments.pushObject(file);
      this.attachmentUploadOnProgress = file?.uploadOnProgress;
    }
  }

  /**
   * Remove target file from the filelist.
   * @param {*} targetFile 
   */
  @action
	deleteAttachment(targetFile) {
    this.model.attachments.removeObject(targetFile);
    this.attachmentUploadOnProgress = false;
  }

  /**
   * Set the attachment upload progress as false after uploading.
   */
  @action
  updateAttachFileSection() {
    this.attachmentUploadOnProgress = false;
  }

  /**
   * This is used to track the file upload status.
   * @param {Object} file 
   */
  @action
  onFileUpdate(file) {
    this.attachmentUploadOnProgress = file?.uploadOnProgress;
  }

/**
 * Action to handle the create modal form submission.
 * Validates the model, sets the template title and type in the service,
 * performs the upload task, and transitions to the new route.
 */
	@action
	async onSubmit() {
		this.showError = true;
		const {
			validations: { isValid },
		} = await this.model.validate();

		if (isValid) {
			this.pirTemplatesService.templateTitle = this.model.title;
			this.pirTemplatesService.templateType = {
				create: !this.model.isUpload,
				upload: this.model.isUpload
			};
      if (this.model.isUpload) {
        this.uploadTemplateAttachment.perform();
      }
			this.router.transitionTo('admin.post-incident-reports.templates.new');
		}
	}

  /**
   * Delete PIR template record after the component is destroyed.
   */
  willDestroy() {
    super.willDestroy(...arguments);
    this.model.rollbackAttributes();
  }
}

// This component is used for the subscribers bulk import, using "UiComponents >> AttachFiles" to upload and validate files
// overwriting 'AttachFiles' css to get desired UI, and passing parameters to get custom test as per the need.
import Component from '@glimmer/component';
import EmberObject, { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { validator, buildValidations } from 'ember-cp-validations';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { getSubscribersCSVDownloadURL } from 'freshservice/utils/modules/status-page/subscriber';
import svgJar from 'freshservice/helpers/svg-jar';
import { camelize } from '@ember/string';
import { getOwner } from '@ember/application';
import { SUBSCRIBER_CSV_FILE_SIZE } from 'freshservice/constants/admin/status-page/subscriber';
export default class StatusPageSubscribersImportSubscribers extends Component {
    csvFileSize = SUBSCRIBER_CSV_FILE_SIZE;
    subscriberSampleCSVURL;
    @service store;
    @service fetch;
    @service flashMessages;
    @service intl;
    @service currentAccount;

    @reads('args.statusPage') statusPage;
    @reads('args.toggleSubscriberImportModal') toggleSubscriberImportModal

    @tracked model;
    @tracked showErrorMessage = false;

    get formScope() {
		return {
			showErrorMessage: this.showErrorMessage
		}
	}

	constructor() {
		super(...arguments);
		this.subscriberSampleCSVURL = getSubscribersCSVDownloadURL(
			this.currentAccount.full_domain
		);
		this.svgImage =  svgJar.compute(['upload'], {
			width: 24,
			height: 24
		}).string
		this.model = EmberObject.create({
			subscribersAttachement: null
		});
		this.model = EmberObject.extend({
			subscribersAttachement: null
		}).extend(buildValidations({
			subscribersAttachement: [
				validator('presence', true),
				validator('attachment', {
					sizeLimit: this.csvFileSize,
					supportedTypes: ['text/csv'],
					messageKeys: {
						invalidTypeError: 'fs.status_page.subscribers.subscriber_import.upload_csv',
						sizeLimitError: 'fs.status_page.subscribers.subscriber_import.file_size'
					}
				})
			]
		})).create(getOwner(this).ownerInjection());
	}
    // Once file is selected, this 'onFileUpload' action called, this action will check the file format,
    // and file size, if any of these fails, it will show the error, else this action uploads file, and return file data
    @action
	async onFileUpload(options) {
		this.showErrorMessage = true;
		const camelizedOptions = Object.keys(options).reduce((acc, key) => {
			acc[camelize(key)] = options[key];
			return acc;
		}, {});
		camelizedOptions.name = camelizedOptions.contentFileName;
		camelizedOptions.size = camelizedOptions.contentFileSize;
		let attachmentData = this.store.createRecord('status-attachment', camelizedOptions)
		this.model.set('subscribersAttachement',attachmentData)
		//eslint-disable-next-line
		return new Promise((resolve, reject) => {
			if(this.model.get('validations.attrs.subscribersAttachement.isInvalid')) {
				reject();
			} else {
				this.model.subscribersAttachement.set('isLoading', true);
				this.model.subscribersAttachement
				.save({
					adapterOptions: {
					statusPageId: this.statusPage.id
					}
				})
				.then(() => {
					resolve();
				})
				.catch(() => {
					this.model.subscribersAttachement.set('networkError', true);
					reject();
				})
				.finally(() => {
					this.model.subscribersAttachement.set('isLoading', false);
				});
			}
		});
	}

    @action
	deleteAttachment() {
		this.showErrorMessage = false;
		set(this.model, 'subscribersAttachement', null)
	}

    @action
	async onImportSubscriber() {
		let isSuccess = false;
		this.showErrorMessage = true;
		let { validations } = await this.model.validate();
		if(validations?.isValid && !this.model.subscribersAttachement.id) {
			this.flashMessages.danger(this.intl.t('fs.status_page.subscribers.subscriber_import.select_file'));
		}
		else if (this.model.subscribersAttachement?.id) {
			try {
				await this.fetch
				.request(`status/pages/${this.statusPage.id}/subscribers/import`, {
					method: 'POST',
					body: {
						attachment_id: this.model.subscribersAttachement.id,
					},
				})
				this.flashMessages.success(this.intl.t('fs.status_page.subscribers.subscriber_import.import_in_progress'));
				isSuccess = true;

			} catch (error) {
				let errorMessageKeyMap = {
					import_in_progress: {
						type: 'info',
						messageKey: 'fs.status_page.subscribers.subscriber_import.import_in_progress',
					},
					invalid_csv_file: {
						type: 'danger',
						messageKey: 'fs.status_page.subscribers.subscriber_import.upload_csv',
					},
					subscriber_limit_exceeded: {
						type: 'danger',
						messageKey: 'fs.status_page.subscribers.subscriber_import.reached_limit_msg',
					},
				},
				defaultErrorMsgObj = {
					type: 'danger',
					messageKey: 'fs.errors.something_went_wrong',
				};
				const errorCode = error.errors[0]?.code;
				let messageObj = errorMessageKeyMap[errorCode] || defaultErrorMsgObj;
				if(messageObj.type === 'info') {
					isSuccess = true;
				}
				this.flashMessages[messageObj.type](this.intl.t(messageObj.messageKey));
			}
			if(isSuccess) {
				this.toggleSubscriberImportModal();
			}
		}
	}
}

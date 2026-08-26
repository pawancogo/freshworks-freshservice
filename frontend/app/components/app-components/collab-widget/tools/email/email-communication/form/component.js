import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { set, action } from '@ember/object';

import { A } from "@ember/array";
import { camelize } from '@ember/string';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import translatePaths from 'freshservice/utils/translate-path-value';
import { NEW_COMMUNICATION_FORM_FIELDS, DESCRIPTION } from 'freshservice/constants/common/collaborations/email-communication';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { EVENT_INSERT_CANNED_RESPONSE } from 'freshservice/constants/common/communication';
import { FROALA_TOOLBAR_OPTIONS_ALL } from 'freshservice/constants/froala-editor/all';
import { getTicketFormFieldsPlaceholders } from 'freshservice/utils/ticket-details-util';
import { insertCannedResponse, convertImageToFileBinary } from 'freshservice/utils/common';
import { task } from 'ember-concurrency';
import { isValidNotifyItem } from 'freshservice/utils/collab-widget';

export default class EmailForm extends Component {
    @reads('args.source') source;
    @service intl;
    @service currentUser;
    @service fetch;
    @service store;
    @service flashMessages;
    @service router;
    @service currentAccount;
		@service currentTheme;

    @tracked formSchema = [];
    @tracked emailCommunicationModel = null;
    @tracked editFormFields = null;
    @tracked imageObject = {};
    @tracked cloudFiles = A([]);
    @tracked attachments = A([]);
    @tracked latestAttachments = A([]);
    @tracked sharedAttachments = A([]);
    @tracked showErrors = false;

    constructor() {
        super(...arguments);
        this.emailCommunicationModel = this.store.createRecord('email-communication');
        this.setModelValues(this.emailCommunicationModel);
				translatePaths(NEW_COMMUNICATION_FORM_FIELDS, this.intl);
        this.editFormFields = NEW_COMMUNICATION_FORM_FIELDS.map((item) => {
            let editItem = Object.assign({}, item);
            if (item['name'] === DESCRIPTION) {
                set(editItem, 'fieldOptions', {
                    ...editItem.fieldOptions,
                    ticketId: this.source.displayId,
                    customEventsArray: [
                        {
                            event: EVENT_INSERT_CANNED_RESPONSE,
                            callback: this.insertCannedResponseContent.bind(this)
                        },
                        { event: 'wrapFont', callback: null }
                    ],
										dynamicPlaceholders: { ticket_fields: this.getTicketFields.bind(this) }
                });
            } else if (item['name'] === 'bannerImageUrl') {
                set(editItem, 'fieldOptions', {
                    ...editItem.fieldOptions,
                    onFileUpload: this.imageUploadObject.bind(this),
                    onRemove: this.removeImageObject.bind(this)
                });
            }
            return editItem;
        });
        this.formSchema = {
            name: 'new-email-form',
            formOptions: { class: 'ember-form' },
            fields: this.editFormFields,
        };
    }

    get isPreviewEmailDisabled() {
        let { validations } = this.emailCommunicationModel;
        return !validations.isValid || this.disabledButton;
    }

    get disabledButton() {
        return this.attachments?.isAny('taskInstance.isRunning') || this.emailCommunicationModel.bannerImageUrl?.isLoading;
    }

    @(task(function* () {
        this.setModelAttachments(this.emailCommunicationModel);
        yield this.emailCommunicationModel.save().then(() => {
            this.flashMessages.success(this.intl.t('collab_widget.email.email_sent_successfully'));
            this.args.onCommunicationSave();
        }).catch(() => {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        });
    }).restartable()) saveEmailCommunication;

    @(task(function* () {
        const imageBlob = convertImageToFileBinary(this.imageObject.content);
        const data = yield fetch(FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions.imageUploadURL, {
			method: "POST",
			body: imageBlob,
			headers: {
					'X-CSRF-Token': this.currentAccount?.getCsrfToken()
			}
        }).then((response) => {
            return response.json();
        });
        this.emailCommunicationModel.set('bannerImageUrl', {
            isLoading: false,
            attachmentUrl: data.link
        });

    }).restartable()) uploadImage;

    @(task(function* () {
        this.setModelAttachments(this.emailCommunicationModel);
        yield this.emailCommunicationModel
            .emailPreview().then((res) => {
                let previewMessage = this.intl.t('collab_widget.email.preview_success_message');
                this.flashMessages.success(previewMessage + " " + `${res.communications.sender_email}`);
            })
            .catch(() => {
                this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'))
            });


    }).restartable()) sendPreviewEmail;

    setModelValues(model) {
        model.setProperties({
            'senderId': this.currentUser.userData.user_id,
            'senderEmail': this.currentUser.userData.user_email,
            'channelType': this.args.channel,
            'displayId': this.source.displayId
        });
    }

    setModelAttachments(model) {
      const validAttachments = (this.latestAttachments || []).filter((file) => !file.limitError && file.id);
      model.attachments = validAttachments;
      const validSharedAttachments = (this.sharedAttachments || []).filter((attachment) => !attachment.limitError);
      model.sharedAttachments = validSharedAttachments?.map((attachment) => +attachment.id);
    }

    cleanupNotifyValue(model) {
        set(model, 'notify', model.notify.filter(isValidNotifyItem));
    }

    camelizeObject(obj) {
        return Object.keys(obj).reduce((acc, key) => {
            acc[camelize(key)] = obj[key];
            return acc;
        }, {});
    }

    @action
    cancelModal() {
        this.emailCommunicationModel.rollbackAttributes();
        this.args.closeModal();
    }

    @action
    sendDraftEmail() {
        let { validations } = this.emailCommunicationModel;
        if (validations.isValid && this.emailCommunicationModel.hasDirtyAttributes) {
            this.sendPreviewEmail.perform();
        } else {
            this.showErrors = true
        }
    }

    @action
    deleteAttachment(targetFile) {
        this.attachments.removeObject(targetFile);
        this.latestAttachments = A(this.latestAttachments.filter((attachment) => (attachment.id && attachment.id !== targetFile.id)));
    }

    @action
    deleteSharedFile(targetFile) {
        this.sharedAttachments.removeObject(targetFile);
    }

    @action
    onCloudFileSelected(cloudFile) {
        A(this.cloudFiles).pushObject(cloudFile);
        this.emailCommunicationModel.send('becomeDirty');
    }

    @action
    deleteCloudFile(targetFile) {
        this.cloudFiles.removeObject(targetFile);
        targetFile.unloadRecord();
    }

    @action
    updateAttachments(fileIds, _actionType, totalFileCount) {
        let files = this.store.peekAll('attachment').filter(file => fileIds.includes(file.id));
        this.latestAttachments = files;
        if (totalFileCount === fileIds.length) {
            this.emailCommunicationModel.send('becomeDirty');
        }
    }

    @action
    onFileSelected(selectedFiles) {
        selectedFiles.map((file) => {
            A(this.attachments).pushObject(file);
            A(this.latestAttachments).pushObject(file);
        });
    }

    @action
    sendCommunication() {
				this.cleanupNotifyValue(this.emailCommunicationModel);
        let { validations } = this.emailCommunicationModel;
        if (validations.isValid && this.emailCommunicationModel.hasDirtyAttributes) {
            this.saveEmailCommunication.perform();
        } else {
            this.showErrors = true
        }
    }

    @action
    insertCannedResponseContent(froalaEditor, selectedCannedResponse) {
			insertCannedResponse(froalaEditor, selectedCannedResponse, this.sharedAttachments, this.currentTheme);
    }

    @action
    removeImageObject() {
        this.emailCommunicationModel.set('bannerImageUrl', null);
    }

    @action
    imageUploadObject(imageObject) {
        if (imageObject) {
            this.imageObject = imageObject;
            this.emailCommunicationModel.set('bannerImageUrl', {
                isLoading: true
            });
            this.uploadImage.perform();
        }
    }

    @action
    onClose() {
        this.emailCommunicationModel.rollbackAttributes();
    }

		getTicketFields() {
			let ticketFormFields = this.store.peekAll(`${MODULE_CONFIG.module}-form-field`);
			return getTicketFormFieldsPlaceholders(ticketFormFields, this.intl);
		}

}

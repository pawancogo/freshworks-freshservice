import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { htmlSafe } from '@ember/template';
import { UPLOAD_STATUS_MAPPING } from 'freshservice/constants/admin/service-request/manage-translation';
import { A } from '@ember/array';
import { capitalize } from '@ember/string';

export default class ModuleServiceRequestManageTranslation extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;
	@service moment;
	@service dateTimeFormats;

	@tracked showDownloadOptionModal;
	@tracked showDltModal;
	@tracked downloadOptionObj = { downloadType: 2 };
	@tracked attachments = A([]);
	wsPrefix = workspaceUrlPrefix();

	get disabledUploadBtn() {
		return this.attachments?.isAny('taskInstance.isRunning') || !this.validAttachments.length;
	}

	get downloadOptionSchema() {
		return {
			fieldOptions: {
				propertyName: 'downloadType',
				labelComponentPath: "ui-components/radio-field-with-description/label",
				choices: [
					{
						value: 2,
						label: this.intl.t('fs.service_request.manage_translation.complete_file'),
						description:  this.intl.t('fs.service_request.manage_translation.complete_file_helpertext'),
					},
					{
						value: 3,
						label:  this.intl.t('fs.service_request.manage_translation.newly_added_fields'),
						description: this.intl.t('fs.service_request.manage_translation.newly_added_fields_helpertext'),
					},
				],
			}
		}
	}

	get modalTitle() {
		return `${capitalize(this.args.selectedLanguage.name)} ${this.intl.t("fs.service_request.manage_translation.translation")}`
	}

	get fileName() {
		return `${capitalize(this.args.selectedLanguage.name)}-${capitalize(this.intl.t("fs.service_request.manage_translation.translation"))}.yml`
	}

	get refreshedTimeText() {
		return `${this.args.lastRefreshed.format(this.dateTimeFormats.getFormat["timeWithHourMin"])}, ${this.args.lastRefreshed.format(this.dateTimeFormats.getFormat["dateWithoutDayFormatted"])}`
	}

	get uploadedStatus() {
		if(this.args.selectedLanguage.status === UPLOAD_STATUS_MAPPING.uploading)
			return `${this.intl.t("fs.form.attachfile.uploading")}... (${this.intl.t("fs.service_request.manage_translation.last_refreshed_at", { time: this.refreshedTimeText })})`
		return `${this.intl.t("fs.service_request.manage_translation.upload_status.uploaded")} ${this.args.selectedLanguage.updatedDate}`
	}

	get isFileUploading() {
		return this.args.selectedLanguage.status === UPLOAD_STATUS_MAPPING.uploading;
	}

	get isOutdatedFile() {
		return this.args.selectedLanguage.status === UPLOAD_STATUS_MAPPING.outdated;
	}

	get showFileInfo() {
		return this.args.selectedLanguage.status && this.args.selectedLanguage.status !== UPLOAD_STATUS_MAPPING.failed;
	}

	get validAttachments() {
		return this.attachments.filter(attachment => !attachment.limitError && attachment.id)
	}

	@action
	onDownloadClick() {
		if(this.isOutdatedFile) {
			this.showDownloadOptionModal = true;
			return;
		}
		this.downloadUploadedFile(2);
	}

	@action
	downloadUploadedFile(type) {
		this.fetch.request(`${this.wsPrefix}service_catalog/manage-translations/${this.args.selectedLanguage.code}/download`, { method: 'POST', body: { type } })
		.then(() => {
			this.flashMessages.info(this.intl.t('fs.service_request.manage_translation.translation_file_download_msg'));
			set(this.downloadOptionObj, "downloadType", 2);
		})
		.catch(err => {
				const errorMsg = err.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
				this.flashMessages.danger(errorMsg);
		})
	}

	@action
	cancelDownloadOptionsModal() {
		this.showDownloadOptionModal = false;
		set(this.downloadOptionObj, "downloadType", 2);
	}

	@action
	onDownloadModalConfirm() {
		this.downloadUploadedFile(this.downloadOptionObj.downloadType);
		this.showDownloadOptionModal = false;
	}

	@action
	onDeleteConfirm() {
		this.fetch.request(`${this.wsPrefix}service_catalog/manage-translations/${this.args.selectedLanguage.code}`, { method: 'DELETE' })
		.then(() => {
			this.flashMessages.success(htmlSafe(this.intl.t('fs.service_request.manage_translation.delete_translation_success_msg', { name: capitalize(this.args.selectedLanguage.name) })));
			this.args.closeUploadModal();
			this.args.fetchLanguageList.perform(true);
		})
		.catch(err => {
				const errorMsg = err.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
				this.flashMessages.danger(errorMsg);
		})
		.finally(() => {
			this.showDltModal = false;
		})
	}

	@action
	toggleDeleteModal() {
		this.showDltModal = !this.showDltModal;
	}

	@action
	onFileSelected(selectedFiles) {
		this.attachments.pushObjects(selectedFiles);
	}

	@action
	deleteAttachment(selectedFile) {
		this.attachments.removeObject(selectedFile);
	}

	@action
	uploadFiles() {
		this.fetch.request(`${this.wsPrefix}service_catalog/manage-translations/${this.args.selectedLanguage.code}/upload`, { method: 'POST', body: { attachments: this.validAttachments.map(attachment => Number(attachment.id)) } })
			.then(() => {
				this.flashMessages.info(htmlSafe(this.intl.t('fs.service_request.manage_translation.upload_success_msg', { name: capitalize(this.args.selectedLanguage.name) })));
				this.args.closeUploadModal();
				this.args.fetchLanguageList.perform(true);
			})
			.catch(err => {
				const errorMsg = err.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
				this.flashMessages.danger(errorMsg);
			})
	}

	@action
	onCancelUpload() {
		this.attachments = A([]);
	}
}

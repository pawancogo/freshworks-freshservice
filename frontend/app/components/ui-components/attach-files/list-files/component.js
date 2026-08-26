import Component from '@ember/component';
import { computed } from '@ember/object';
import { inject as service } from '@ember/service';
import { get, set } from '@ember/object';

import { translateSafeArgs } from 'freshservice/utils/attachment-utils';

const CLOUD_FILE_BY_PROVIDER_NAME = {
	'dropbox': 'fs.form.attachfile.dropbox',
	'box': 'fs.form.attachfile.box',
	'google_drive': 'fs.form.attachfile.google_drive',
	'one_drive': 'fs.form.attachfile.one_drive'
};

export default Component.extend({
	intl: service(),
	classNames: ['list-file-item'],
	classNameBindings: [
		'file.attachmentUrl:uploaded',
		'file.limitError:limit-error',
		'file.failed:failed',
		'file.taskInstance.isRunning:upload-on-progress',
		'file.provider:cloud-file',
		'file.provider:uploaded',
		'file.isNew:new-attachment',
		'file.isNewFile:new-attachment',
		'file.taskInstance.isRunning:new-attachment',
		'isSelectedAttachment:selected',
		'file.securityError:security-error'
	],
	fileToDelete: '',
	toggleConfirmDeleteModal: false,

	fileInfo: computed('file.provider', function(){
		return get(this, 'intl').t(CLOUD_FILE_BY_PROVIDER_NAME[get(this, 'file.provider')]);
	}),

	fileAttachmentUrl: computed('file.{provider,canonicalPath}', 'attachmentUrl', function() {
		if (this.file.attachmentUrl || this.file.provider) {
			return this.file.attachmentUrl;
		} else {
			return this.file.canonicalPath;
		}
	}),

	removeAttachmentLabel: computed('file.name', function () {
		return this._getFileTranslation('fs.form.attachfile.remove_attachment', 'attachment');
	}),

	downloadAttachmentLabel: computed('file.name', function () {
		return this._getFileTranslation('fs.form.attachfile.download_attachment_with_name', 'attachment_name');
	}),

	_getFileTranslation(key, nameKey) {
		// This is a temp solution, the proper fix should be implemented in the pirate placeholder logic within the intl service.
		return translateSafeArgs(this.intl, key, { [nameKey]: this.file.name });
	},

	deleteConfirmCB() {
		let target = get(this, 'fileToDelete');
		if (target.provider) {
			this.deleteCloudFile(target);
		} else {
			this.deleteFile(target);
		}
	},

	actions: {
		deleteAttachment(targetFile) {
			set(this, 'fileToDelete', targetFile);
			if (this.showDeleteConfirmation) {
				if (targetFile.isNewFile || targetFile.isNew) {
					this.deleteConfirmCB();
				} else {
					set(this, 'toggleConfirmDeleteModal', true)
				}
			} else {
				this.deleteConfirmCB();
			}
		},

		onDeleteConfirm() {
			this.deleteConfirmCB();
		},

		onDeleteConfirmCancel() {
			set(this, 'toggleConfirmDeleteModal', false)
		}
	}
});

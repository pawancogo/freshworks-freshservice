import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

import { getFileType } from 'freshservice/utils/file-preview-utils';
import { SUPPORTED_FILE_TYPES } from 'freshservice/constants/attachments';

export default class FilePreviewComponent extends Component {

	@tracked isFileLoaded = !this.isSupportedFileType;

	get fileUrl() {
		return this.args.attachment.attachmentUrl;
	}

	get fileType() {
		return getFileType(this.args.attachment);
	}

	get isSupportedFileType() {
		return SUPPORTED_FILE_TYPES.includes(this.fileType);
	}

	@action
	afterLoaded() {
		this.isFileLoaded = true;
	}

	@action
	afterAttachmentChange() {
		this.isFileLoaded = !this.isSupportedFileType;
	}
}

import { create, isVisible, clickable, count, collection, hasClass, text, isPresent } from 'ember-cli-page-object';
import { triggerEvent } from '@ember/test-helpers';

export default create({
	hasAttachFilesContainer: isVisible('[data-test-id="attach-files"]'),
	hasAttachFilesBtn: isVisible('[data-test-id="attach-files"] #attach_file'),
	hasExtraInfo: isVisible('[data-test-id="attach-files"] .attach-help-size'),
	hasLoader: isPresent('[data-test-id="attached-file"] .attach-file-loader'),
	hasDragAndDrop: isVisible('[data-test-id="attachment-list-container-drag-drop"] .drop-zone-container'),
	isDragAndDropZoneHidden: hasClass('hide-drag-drop', '[data-test-id="attachment-list-container-drag-drop"] .drop-zone-container'),
	hasUnsupportedDataWarningModal: isVisible('.unsupported-content-warning'),
	closeUnsupportedDataWarningModal: clickable('[data-test-id="modal-submit"]'),
	unsupportedDataWarningModalText: text('.unsupported-content-warning'),
	hasAttachmentDeleteIcon: isVisible('[data-test-id="attach-files"] [data-test-id="delete-btn"]'),
	isCustomDropTextMessageShown: ('[data-test-id="attachment-list-container-drag-drop"] .drop-zone-container  .drag-drop-zone .drop-text-message'),
	isCustomFileTextMessageShown: ('[data-test-id="attachment-list-container-drag-drop"] .drop-zone-container  .drag-drop-zone .file-size-message'),
	isCustomUploadIconShown: ('[data-test-id="attachment-title"] svg'),
	openAttachOptionsList: clickable('.attach-files-btn'),
	openOneDrivePicker: clickable('[data-test-id="one-drive-integration"]'),

	async addAttachment(fileName) {
		await triggerEvent('input#attach_file', 'change', { files: [new File([fileName], fileName)] });
	},
	async dropAttachments(fileName, type) {
		await triggerEvent('[data-test-id="attachment-list-container-drag-drop"]', 'drop', {
			dataTransfer: {
				files: [new File([fileName], fileName, { type: type })]
			}
		});
	},
	async dragOver(fileName) {
		await triggerEvent('[data-test-id="attachment-list-container-drag-drop"]', 'dragover', {
			dataTransfer: {
				files: [new Blob([fileName])]
			}
		});
	},
	async dragEnter(fileName) {
		await triggerEvent('[data-test-id="attachment-list-container-drag-drop"]', 'dragenter', {
			dataTransfer: {
				files: [new Blob([fileName])]
			}
		});
	},
	async dragLeave() {
		await triggerEvent('[data-test-id="attachment-list-container-drag-drop"]', 'dragleave', {});
	},
	removeAttachment: collection('[data-test-id="attached-file"]', {
		deleteFile: clickable('.delete-file')
	}),
	attachmentsCount: count('[data-test-id="attached-file"]'),
	isCustomInvalidAttachmentErrorVisible: isVisible('[data-test-id="custom-invalid-ext-error"]'),
});

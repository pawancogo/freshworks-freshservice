import {
	create,
	clickable,
	isVisible,
	collection
} from 'ember-cli-page-object';
import { triggerEvent } from '@ember/test-helpers';

const SELECTORS = {
	supportedListTableItem: '.manage-translation-page-wrapper .supported-lang-table-list-container .supported-lang-table-item',
	primaryLangDownloadBtn: '.manage-translation-page-wrapper .primary-lang-section .btn[data-test-id="primary-lang-download-btn"]',
	firstRowEditBtn: '.manage-translation-page-wrapper .supported-lang-table-list-container .supported-lang-table-item:first-child .edit-btn',
	uploadFileModal: '.translation-file-upload-modal',
	fileOutDatedWarning: '.outdated-file-warning',
	downloadBtn: '.attachment-container .btn[data-test-id="download-btn"]',
	downloadOptionModal: '.download-option-modal',
	modalDownloadBtn: '.download-option-modal .btn[data-test-id="cancel-confirmation-submit"]',
	downloadOptionModalCancelBtn: '.download-option-modal .btn[data-test-id="cancel-confirmation-cancel"]',
	dltBtn: '.attachment-container .btn[data-test-id="dlt-btn"]',
	deleteConfirmationModal: '.delete-confirmation-modal',
	dltModalSubmitBtn: '.delete-confirmation-modal .btn[data-test-id="cancel-confirmation-submit"]',
	dltModalCancelBtn: '.delete-confirmation-modal .btn[data-test-id="cancel-confirmation-cancel"]',
	dltFileBtn: '.attachment-list .delete-file',
	attachmentFileList: '.attachment-list',
	attachmentFile: '.attachment-list .list-file-item',
	uploadFileBtn: '.upload-files-wrapper .btn[data-test-id="file-upload-btn"]',
	cancelFileBtn: '.upload-files-wrapper .btn[data-test-id="file-cancel-btn"]',
	uploadFileSection: '.upload-files-wrapper',
	uploadModalCloseBtn: '.translation-file-upload-modal button[data-test-id="ember-modal-close"]'
}

export default create({
	supportedLanguageList: collection(SELECTORS.supportedListTableItem),
	clickPrimaryLangDownloadBtn: clickable(SELECTORS.primaryLangDownloadBtn),
	clickFirstRowEditBtn:  clickable(SELECTORS.firstRowEditBtn),
	isUploadFileModalVisible: isVisible(SELECTORS.uploadFileModal),
	isFileOutDatedWarningVisible: isVisible(SELECTORS.fileOutDatedWarning),
	clickDownloadBtn: clickable(SELECTORS.downloadBtn),
	isDownloadOptionModalVisible: isVisible(SELECTORS.downloadOptionModal),
	clickModalDownloadBtn: clickable(SELECTORS.modalDownloadBtn),
	clickDownloadOptionModalCancelBtn: clickable(SELECTORS.downloadOptionModalCancelBtn),
	clickDltBtn: clickable(SELECTORS.dltBtn),
	isDeleteConfirmationModalVisible: isVisible(SELECTORS.deleteConfirmationModal),
	clickDltModalSubmitBtn: clickable(SELECTORS.dltModalSubmitBtn),
	clickDltModalCancelBtn: clickable(SELECTORS.dltModalCancelBtn),
	async addAttachment(fileName) {
		await triggerEvent('input#attach_file', 'change', { files: [new Blob([fileName])] });
	},
	deleteAttachment: clickable(SELECTORS.dltFileBtn),
	attachmentFileList: collection(SELECTORS.attachmentFile),
	uploadFile: clickable(SELECTORS.uploadFileBtn),
	cancelUploadFile: clickable(SELECTORS.cancelFileBtn),
	isAttachmentFileListVisible: isVisible(SELECTORS.attachmentFileList),
	isUploadFileSectionVisible: isVisible(SELECTORS.uploadFileSection),
	closeUploadModal: clickable(SELECTORS.uploadModalCloseBtn)
})

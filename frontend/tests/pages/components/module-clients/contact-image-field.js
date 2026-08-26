import { triggerEvent } from '@ember/test-helpers';
import { create, text, clickable, isPresent } from 'ember-cli-page-object';

const dialogContainer = '.contact-image-upload-modal';
const imageCropContainer = '.img-crop-container';
const uploadButton = '#contact-upload-btn';
const removeButton = '#contact-remove-btn';
const image = 'img[data-test-user="user-avatar"]';

export default create({
    isUploadBtnPresent: isPresent(uploadButton),
		uploadBtnText: text(uploadButton),
    isDeleteBtnPresent: isPresent(removeButton),
		clickUploadBtn: clickable(uploadButton),
		clickRemoveBtn: clickable(removeButton),
		isImageCropContainerVisible: isPresent(imageCropContainer),
		imageCropModalHeaderText: text(`${dialogContainer} #modal-title`),
		cancelAction: clickable(`${dialogContainer} [data-test-id="modal-cancel"]`),
		submitAction: clickable(`${dialogContainer} [data-test-id="modal-submit"]`),
		isImageVisible: isPresent(image),
    async touchContactImage(fileContent, type = 'image/png') {
        await triggerEvent('input#logo-uploader', 'change', { files: [new Blob([fileContent], { type })] });
    },
		errorMsg: text(`${dialogContainer} .upload-file-error-container .error-text`)
});

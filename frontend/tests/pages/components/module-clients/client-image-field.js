import { triggerEvent } from '@ember/test-helpers';
import { create, text, clickable, isPresent } from 'ember-cli-page-object';

const dialogContainer = '.client-image-upload-modal';
const imageCropContainer = '.img-crop-container';
const image = '#client-img';
const imageContainer = '.image-container';
const editButton = `${imageContainer} .edit-btn`;
const deleteButton = `${imageContainer} .delete-btn`;
const imageUploadText = '.image-upload-text';

export default create({
    async touchClientImage(fileContent, type = 'image/png') {
        await triggerEvent('input#logo-uploader', 'change', { files: [new Blob([fileContent], { type })] });
    },
    headerText: text(`${dialogContainer} #modal-title`),
    errorMsg: text(`${dialogContainer} .upload-file-error-container .error-text`),
    cancelAction: clickable(`${dialogContainer} [data-test-id="modal-cancel"]`),
    submitAction: clickable(`${dialogContainer} [data-test-id="modal-submit"]`),
    isImageCropVisible: isPresent(imageCropContainer),
    isImageVisible: isPresent(image),
    isEditVisible: isPresent(editButton),
    isDeleteVisible: isPresent(deleteButton),
    clickEdit: clickable(editButton),
    clickDelete: clickable(deleteButton),
    isImageUploadPromptVisible: isPresent(imageUploadText)
});
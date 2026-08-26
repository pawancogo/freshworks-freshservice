import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { BYTES_TO_MB_CONVERTER } from 'freshservice/constants/app-constants';
import { debounce } from '@ember/runloop';
import { MAGIC_NUMBERS } from 'freshservice/constants/common/image';
import { IMAGE_CROP_OPTIONS, CLIENT_IMAGE_MAX_SIZE_IN_MB } from 'freshservice/constants/clients/common';

export default class ModuleClientsNewImageField extends Component {
	//ref
	@tracked logoUploaderRef;

	@tracked showUploadModal = false;
	@tracked selectedImageData;
	@tracked clientLogo = this.args.model.workspaceLogo;
	@tracked isSelectedFileNotValid;
	imageUploadData = {};
	imageCropOptions = IMAGE_CROP_OPTIONS;
	maxFileSize = CLIENT_IMAGE_MAX_SIZE_IN_MB;

	@action
	openUploadModal() {
		this.showUploadModal = true;
	}

	@action
	closeUploadModal() {
		this.showUploadModal = false;
	}

	/* istanbul ignore next */
	@action
	triggerInputFile() {
		this.logoUploaderRef.value = '';
		// opens native file dialog
		this.logoUploaderRef?.click();
	}

	/* istanbul ignore next */
	@action
	onClickChangeBtn() {
		this.triggerInputFile();
	}

	@action
	setLogoUploaderRef(element) {
		this.logoUploaderRef = element;
	}

	@action
	editImage() {
		if(!this.selectedImageData) {
			// in edit view the preview image is not loaded and clicking on edit will open file picker
			this.triggerInputFile();
			return;
		}
		// show the loaded image to edit
		this.openUploadModal();
	}

	@action
	deleteImage() {
		this.logoUploaderRef.value = '';
		this.setImageFieldData(null);
		this.clientLogo = null;
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	isFileSizeValid(file) {
		return file.size / BYTES_TO_MB_CONVERTER <= this.maxFileSize;
	}

	isMimeTypeValid(file) {
		return this.args.validImageTypes.includes(file.type);
	}

	validateMagicNumber(file) {
		const reader = new FileReader();
		reader.onload = (e) => {
			const arrayBuffer = e.target.result;
			const uint8Array = new Uint8Array(arrayBuffer);
			const magicNumber = MAGIC_NUMBERS[file.type];

			if (!this.validateMagicNumberContent(uint8Array, magicNumber)) {
				this.isSelectedFileNotValid = true;
				this.openUploadModal();
				return;
			}
			this.isSelectedFileNotValid = false;
			// If magic number validation passes, read the entire file
			this.readFullFile(file);
		};

		// Read the first few bytes of the file to validate the magic number
		const blob = file.slice(0, 4);
		reader.readAsArrayBuffer(blob);
	}

	readFullFile(file) {
		const fullReader = new FileReader();
		fullReader.onload = (fullEvent) => {
			const uploadedImageData = {
				dataUrl: fullEvent.target.result,
				imageData: {
					content_file_name: file.name,
					content_content_type: file.type,
					content_updated_at: parseInt(file.lastModified, 10) / 1000,
				},
			};
			this.selectedImageData = uploadedImageData.dataUrl;
			this.imageUploadData = uploadedImageData.imageData;
			this.openUploadModal();
		};
		fullReader.readAsDataURL(file);
	}

	@action
	onImageUpload(event) {
		if (event.target.files && event.target.files[0]) {
			const file = event.target.files[0];

			// Check file size and mime type
			if (!this.isFileSizeValid(file) || !this.isMimeTypeValid(file)) {
				this.isSelectedFileNotValid = true;
				this.openUploadModal();
				return;
			}
			this.isSelectedFileNotValid = false;
			this.validateMagicNumber(file);
		}
	}

	validateMagicNumberContent(uint8Array, magicNumber) {
		for (let i = 0; i < magicNumber.length; i++) {
			if (uint8Array[i] !== magicNumber[i]) {
				return false;
			}
		}
		return true;
	}

	@action
	onImageCrop(cropperData) {
		debounce(this, this.setCroppedImageData, cropperData, 100);
	}

	setCroppedImageData(cropperData) {
		const croppedCanvasData = cropperData.getCroppedCanvas();
		croppedCanvasData?.toBlob((blob) => {
			this.imageUploadData.content = croppedCanvasData.toDataURL(
				this.imageUploadData.content_content_type
			);
			this.imageUploadData.content_file_size = blob.size;
		});
	}

	@action
	setImageFieldData(data) {
		this.args.update(this.args.model, this.args.propertyName, data);
	}

	@action
	setCroppedImage() {
		this.showUploadModal = false;
		this.clientLogo = this.imageUploadData.content;
		this.args.model.preferences = {
			logo_icon: '',
		};
		this.setImageFieldData(this.imageUploadData);
	}

	@action
	cancelCrop() {
		this.isSelectedFileNotValid = false;
		this.showUploadModal = false;
		this.logoUploaderRef.value = '';
	}

	@action
	handleKeyUp(event) {
		if (event.key === 'Enter' || event.key === ' ') {
			event.preventDefault();
			this.triggerInputFile();
		}
	}

	willDestroy() {
		this.logoUploaderRef = null;
		super.willDestroy(...arguments);
	}
}

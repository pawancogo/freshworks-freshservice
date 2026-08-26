import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

import { debounce } from '@ember/runloop';
import { IMAGE_CROP_OPTIONS, WORKSPACE_ICONS, IMAGE_FILE_SIZE_MAX_IN_MB } from 'freshservice/constants/workspace/common';

export default class AdminModuleWorkspacesEditLogoComponent extends Component {

	@tracked workspaceLogo = this.args.workspaceModel.workspaceLogo;
	@tracked selectedImageData;
	@tracked showImgCropSection = false;
	@tracked selectedLogoIcon = this.args.workspaceModel.preferences?.logo_icon;

	imageUploadData = {};
	workspaceIcons = WORKSPACE_ICONS;
	maxFileSize = IMAGE_FILE_SIZE_MAX_IN_MB;
	imageCropOptions = IMAGE_CROP_OPTIONS;

	get hasLogo() {
		return this.workspaceLogo || this.selectedLogoIcon;
	}

	@action
	changeLogo(imageUploadData) {
		this.selectedImageData = imageUploadData.dataUrl;
		this.showImgCropSection = true;
		this.args.hideBasicDetailsSection(true);
		this.imageUploadData = imageUploadData.imageData;
	}

	calculatePosition(trigger) {
		const style = {
			left: trigger.closest('.logo-wrapper').getBoundingClientRect().width - 56,
			top: -24
		};
		return { style };
	}

	@action
	setCroppedImage() {
		this.showImgCropSection = false;
		this.args.hideBasicDetailsSection(false);
		this.workspaceLogo = this.imageUploadData.content;
		this.selectedLogoIcon = '';
		this.args.workspaceModel.preferences.logo_icon = '';
		this.args.setWorkspaceLogoData(this.imageUploadData);
	}

	setCroppedImageData(cropperData) {
		const croppedCanvasData = cropperData.getCroppedCanvas();
		croppedCanvasData.toBlob((blob) => {
			this.imageUploadData.content = croppedCanvasData.toDataURL(this.imageUploadData.content_content_type);
			this.imageUploadData.content_file_size = blob.size;
		})
	}

	@action
	onImageCrop(cropperData) {
		debounce(this, this.setCroppedImageData, cropperData, 100);
	}

	@action
	onRemoveLogo() {
		this.workspaceLogo = '';
		this.selectedLogoIcon = '';
		this.args.workspaceModel.preferences.logo_icon = '';
		this.args.setWorkspaceLogoData(null);
	}

	@action
	setLogoIcon(imgData) {
		if(this.args.workspaceModel.workspaceLogo) {
			this.workspaceLogo = '';
			this.args.workspaceModel.workspaceLogo = null;
		}
		this.selectedLogoIcon = imgData.name;
		this.args.workspaceModel.preferences.logo_icon = imgData.name;
	}

	@action
	hideImgCropSection() {
		this.showImgCropSection = false;
		this.args.hideBasicDetailsSection(false);
	}
}

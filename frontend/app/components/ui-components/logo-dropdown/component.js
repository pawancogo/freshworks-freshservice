import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

import { BYTES_TO_MB_CONVERTER } from 'freshservice/constants/app-constants';
import { getLastFileModifiedTime } from 'freshservice/utils/attachment-utils';

export default class UiComponentsMultitabNavComponent extends Component {

	@tracked selectedIconId = this.args.selectedIconId;
	@tracked isSelectedFileNotValid = false;

	iconSelectionDropdown;

	@action
	onOpen() {
		if(this.isSelectedFileNotValid) {
			this.isSelectedFileNotValid = false;
		}
	}

	@action
	onIconSelect(icon) {
		this.iconSelectionDropdown.actions.close();
		this.args.onIconSelect(icon);
	}

	@action
	setDropdownRef(dropdown) {
		this.iconSelectionDropdown = dropdown;
	}

	@action
	onImageUpload(event) {
		if (event.target.files && event.target.files[0]) {
			const reader = new FileReader();
			let fileData;
			reader.onload = (e) => {
				let file =  event.target.files[0];
				if((file.size / BYTES_TO_MB_CONVERTER) > this.args.maxImageFileSize) {
					this.isSelectedFileNotValid = true;
					return;
				} else {
					this.isSelectedFileNotValid = false;
				}
				let fileLastModifiedAt = getLastFileModifiedTime(file.lastModified);
				const uploadedImageData = {
					dataUrl: e.target.result,
					imageData: {
						content_file_name: fileData.name,
						content_content_type: fileData.type,
						content_updated_at: fileLastModifiedAt 
					}
				}
				this.args.onImageUpload(uploadedImageData);
			};
			fileData = event.target.files[0];
			reader.readAsDataURL(fileData);
		}
	}

	@action
	onRemoveLogo(){
		this.selectedIconId = '';
		this.args.onRemoveLogo();
	}
}

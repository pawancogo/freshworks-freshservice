import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { DEFAULT_IMAGE } from 'freshservice/constants/portal-designer';
import { isSameImage } from 'freshservice/utils/portal-designer';

export default class PDImageSettingBGComponent extends Component {
	@service('portal-builder') builder;

	@tracked background = this.args.background;

	//* Assuming childId will always be there as this is image component
	@tracked onUploadSuccess = this.closuredUpload;

	get isDefaultImage(){
		return isSameImage(this.background, DEFAULT_IMAGE);
	}

	get thumbnailImage(){
		if(this.isDefaultImage) return '';
		return `background-image: url('${this.background}')`;
	}
	/**
	 * Using Closure here to avoid image getting uploaded in different component, when the user switch to another component while the image being uploaded
	 */
	get closuredUpload(){
		let selectionId = this.builder.selectionId;
		let childIds = this.builder.selectionData.childIds;
		let self = this;

		return function(image){
			self.updateBackground(selectionId, childIds, image);
		};
	}

	@action
	updateBackground(selectionId=this.builder.selectionId, childIds=this.builder.selectionData.childIds, image=DEFAULT_IMAGE){

		this.builder.sendToPortal({
			type: 'updateAttribute',
			ceId: selectionId,
			childSelector: 'img',
			attribute: 'src',
			value: image
		});
		if(selectionId === this.builder.selectionId) this.background = image;
		this.args.onPropertyChange('src', image, childIds[0]);
	}

	@action
	deleteImage(){
		this.updateBackground();
	}

	@action
	updateThumbnail(){
		this.background = this.args.background;
	}

	@action
	updateUploadCallback(){
		this.onUploadSuccess = this.closuredUpload;
	}
}

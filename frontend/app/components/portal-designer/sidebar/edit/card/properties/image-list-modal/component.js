import Component from '@glimmer/component';

import { action } from '@ember/object';

import { CARD_IMAGES } from 'freshservice/constants/portal-designer'

export default class ImageListModalComponent extends Component {
	images = CARD_IMAGES;

	@action
	onDone() {
		this.args.toggle();

		const selectedImage = this.selectedImage;
		if (!selectedImage) return;

		this.args.onChange(selectedImage);
	}
}
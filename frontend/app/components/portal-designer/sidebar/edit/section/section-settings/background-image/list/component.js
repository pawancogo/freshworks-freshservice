import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import { STOCK_BACKGROUND_IMAGES } from 'freshservice/constants/portal-designer';
import { isSameImage } from 'freshservice/utils/portal-designer';

export default class ListComponent extends Component {
  @service('portal-builder') builder;

	stockImages = STOCK_BACKGROUND_IMAGES;
	isSameImage = isSameImage;

  @action 
  onDone() {
		const imageName = document.querySelector("input[type='radio'][name='background-image']:checked").value;

		let backgroundValue;
		if (imageName === 'none') {
			backgroundValue = this.builder.styleData.backgroundColor;
		} else {
			const backgroundData =  this.stockImages.findBy('name', imageName);
			backgroundValue = this.getBackground(backgroundData);
		}

		this.args.updateBackground(backgroundValue);

		this.builder.sendToPortal({
			type: 'styleUpdate',
			ceId: this.builder.selectionId,
			propertyName: 'background',
			value: backgroundValue
		});

		this.builder.updateStyle({
			template: this.builder.templateName,
			elementId: this.builder.selectionId ,
			propertyName: 'background',
			value: backgroundValue
		});

		this.args.toggleBannerOverlay();
  }

	getBackground({ background, image, position }) {
		const value = background || `${image} ${position || '0 0'} / cover`;

		//Concatenate the color value to the background value, assuming the background value to not have a color value in itself
		return `${value} ${this.builder.styleData.backgroundColor}`;
	}
}

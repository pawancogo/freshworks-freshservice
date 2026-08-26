import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import { STOCK_BACKGROUND_IMAGES } from 'freshservice/constants/portal-designer';
import { isSameImage } from 'freshservice/utils/portal-designer';

export default class BackgroundImageComponent extends Component {
  @service('portal-builder') builder;

  @tracked bannerOverlayVisible = false;
	@tracked background = this.portalBackgroundValue;
	@tracked bgImage = this.backgroundStyle.backgroundImage;

	get portalBackgroundValue() {
		return this.args.background;
	}

	get thumbnailImage() {
		const thumbnailURL = STOCK_BACKGROUND_IMAGES.find(({ image }) => {
			return isSameImage(image, this.bgImage);
		})?.thumbnailURL;

		if (thumbnailURL)
			return `url("${thumbnailURL}")`

		return this.bgImage;
	}

	get isControlsShown() {
		return !this.isStockImageSet && !this.isNoImageSet;
	}

	/* Returns the individual background property declarations using the background value */
	get backgroundStyle() {
		return new DOMParser().parseFromString(`<div style='background: ${this.background}'>`, 'text/html').body.childNodes[0].style;
	}

	get isNoImageSet() {
		return this.bgImage === 'none' || this.bgImage === 'initial';
	}

	get isStockImageSet() {
		return STOCK_BACKGROUND_IMAGES.any(({ image }) => {
			return isSameImage(image, this.bgImage);
		})
	}

  @action toggleBannerOverlay(){
    this.bannerOverlayVisible = !this.bannerOverlayVisible;
  }

	@action
	onUploadSuccess(url) {
		let property, value;
		
		if (this.isStockImageSet || this.isNoImageSet) {
			property = 'background';
			//Concatenate the color value to the background value, assuming the background value to not have a color value in itself
			value = `url("${url}") no-repeat ${this.builder.styleData.backgroundColor}`;
			this.updateBackground(value);
		} else {
			property = 'background-image';
			value = `url("${url}")`;
			this.bgImage = `url("${url}")`;
		}

		this.builder.sendToPortal({
			type: 'styleUpdate',
			ceId: this.builder.selectionId,
			propertyName: property,
			value
		});

		this.builder.updateStyle({
			template: this.builder.templateName,
			elementId: this.builder.selectionId,
			propertyName: property,
			value: value
		});
	}

	@action
	updateBackground(background) {
		this.background = background;
		this.bgImage = this.backgroundStyle.backgroundImage;
	}
}

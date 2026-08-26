import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class UiComponentsTabbedCarouselComponent extends Component {

	@tracked activeIndex = 0;

	get activeTabContent() {
		return this.args.tabMappings[this.activeIndex];
	}

	get isPrevDisabled() {
		return (!this.args.allowCarousel && this.activeIndex === 0)
	}

	get isNextDisabled() {
		return (!this.args.allowCarousel && this.activeIndex === this.args.carouselScreenLength - 1)
	}

	get hasIllustration() {
		return this.activeTabContent.illustration;
	}

	get hasInfoContent() {
		return (this.activeTabContent.description && this.activeTabContent.carouselTitle);
	}

	@action
	navigateTabs(currentIndex) {
		if (currentIndex > this.args.carouselScreenLength - 1) {
			this.activeIndex = 0;
		}
		else if (currentIndex < 0) {
			this.activeIndex = this.args.carouselScreenLength - 1;
		}
		else {
			this.activeIndex = currentIndex;
		}
	}
}

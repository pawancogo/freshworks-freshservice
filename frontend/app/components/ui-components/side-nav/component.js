import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class UiComponentsSideNavComponent extends Component {

	@tracked currentActiveTab = this.args.defaultTab;

	/**
	 * @param {string} selector -> Id of the element to which the transition should happen
	 * @param {number} yOffset -> offset to adjust the scroll position
	*/
	_scrollTo(selector, yOffset = 0) {
		const element = document.querySelector(`[data-nav-content-name="${selector}"]`);
		if (!element) return;

		if (window.mode === 'modern-ui') {
			const container = document.querySelector('.page-layout__page-wrapper');
			if (container) {
				const containerTop = container.getBoundingClientRect().top;
				const targetTop = element.getBoundingClientRect().top;
				const scrollOffset = targetTop - containerTop + container.scrollTop - yOffset;

				container.scrollTop = scrollOffset;
			}
		} else {
			const scrollPos = element.getBoundingClientRect().top + window.pageYOffset - yOffset;
			window.scrollTo({ top: scrollPos, behavior: 'smooth' });
		}
	}

	@action
	setCurrentTab(tabName) {
		this.currentActiveTab = tabName;
		if (this.args.scrollToSection) {
			this._scrollTo(tabName);
		}
	}


}

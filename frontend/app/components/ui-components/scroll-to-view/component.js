import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { assert } from '@ember/debug';
import { debounce } from "@ember/runloop";
import { reads } from 'macro-decorators';

const ICON_UP = 'chevron-up';
const ICON_DOWN = 'chevron-down';

const HTML_ELEMENT = 'HTML';

// scroll event type - scrollend / scroll based on the browser supports
const scrollEventType = 'onscrollend' in window ? 'scrollend' : 'scroll';

/**
* Component: UiComponentsScrollToView
*
* Description:
*   Component for showing 'Scroll Up/Down' Button in the screen
*   Whenever we scroll, based on the scrollTop position will set either Scroll Up / Scroll Down
*   Whenever we click on the button, will go either top or bottom of the page / container
*
* Options :
*    1. selector = if we pass the selector, we will get the element with that selector
*       and add scroll event listeners on it. If its not passed, we will take window object
*       to add the event.
*
* Sample Usage: <UiComponents::ScrollToView selector=".target-class" />
*
*/
export default class UiComponentsScrollToViewComponent extends Component {
	scrollEventElement;
	resizeObserver;
	element;

	@tracked canShowScroll;

	@reads('args.selector') selector;

	@tracked isScrollTop = true;

	@service intl; 

	get name() {
		return this.isScrollTop ? this.intl.t('fs.common.scroll_down') : this.intl.t('fs.common.scroll_up');
	}

	get ariaLabel() {
		return this.isScrollTop ? this.intl.t('fs.common.scroll_down_desc') : this.intl.t('fs.common.scroll_up_desc');
	}

	get iconName() {
		return this.isScrollTop ? ICON_DOWN : ICON_UP;
	}

	constructor() {
		super(...arguments);
		this.element = this.getScrollElement();
		assert('Element with the passed selector is not available', this.element);
		if (this.element) {
			this.setCanShowScroll();

			// Using resize observer to check for change in the height of the element and show Scroll down component.
			this.resizeObserver = new ResizeObserver(this.debouncedOnResize.bind(this));
			this.resizeObserver.observe(this.element);

			// We are attaching the event to the window object if we are not passing any specific selector.
			this.setScrollEventElement();
			this.scrollEventElement.addEventListener(scrollEventType, this.handleScrollDebounced.bind(this));
		}
	}

	debouncedOnResize() {
        debounce(this, this.setCanShowScroll, 1000);
    }

	/**
	 * Will show the scroll up/down button based on the client height and scroll height.
	 */
	setCanShowScroll() {
		this.canShowScroll = this.element.clientHeight < this.element.scrollHeight;
	}

	setScrollEventElement() {
		this.scrollEventElement = (HTML_ELEMENT === this.element.tagName) ? window : this.element;
	}

	/**
	 * Here we are checking if the selector is given, if so we are taking that.
	 * Else we take html element , based on the condition of scrollHeight is greater than the
	 * client Height which differs for each browser.
	 * 
	 * @returns corresponding element to handle the scroll events
	 */
	getScrollElement() {
		const html = document.documentElement;
		if (this.selector) {
			return document.querySelector(this.selector);
		}
		return html;
	}

	/**
	 * We are setting the scrollTop to be true/false, based on the position of the scroll.
	 */
	handleScrollEvent() {
		let { scrollTop, clientHeight, scrollHeight } = this.element;
		this.isScrollTop = ((scrollTop + clientHeight) < (scrollHeight - 100));
	}

	handleScrollDebounced() {
		debounce(this, this.handleScrollEvent, 100);
	}

	/**
	 * Will scroll to either top/bottom of the passed element and if selector is not provided
	 * we are using window object.
	 */
	@action
	scrollToPosition() {
		const targetScrollTop = this.isScrollTop ? this.element.scrollHeight : 0;
		// Use scrollTo with smooth behavior for window, direct scrollTop for HTML elements
		if (this.scrollEventElement === window) {
			this.scrollEventElement.scrollTo({
				top: targetScrollTop,
				behavior: 'smooth',
			});
		} else {
			this.scrollEventElement.scrollTop = targetScrollTop;
		}
	}

	/**
	 * Removing the event listener on destroy
	 */
	willDestroy() {
		super.willDestroy(...arguments);
		this.resizeObserver.unobserve(this.element);
        this.resizeObserver.disconnect();
		this.scrollEventElement?.removeEventListener(scrollEventType, this.handleScrollDebounced);
	}
}
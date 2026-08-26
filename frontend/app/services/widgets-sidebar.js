import Service from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { sendEvent } from "@ember/object/events";
import { run } from '@ember/runloop';
import { REQ_INFO } from 'freshservice/constants/widgets-sidebar/tickets/details';

// scroll to accordion and open animation take 300ms, so opening dropdown after 400ms
const OPEN_DROPDOWN_DELAY = 400;

// Scroll threshold based on user screen resolution
const SCROLL_CONT_THRESHOLD = 1100;

/**
 * class WidgetsSidebarService
 * 
 * applicationWidgets - will hold installed native apps based on the rendered page.
 * mkpWidgets - will hold marketplace apps based on the rendered page.
 * selectedWidget - currently selected widget.
 * widgetsScrollContainer - scroll container inside which widgets are rendered.
 * 
 * This service would hold all apps list and logic to scroll to specific widget on user selection.
 * 
 */
export default class WidgetsSidebarService extends Service {
	@tracked applicationWidgets = [];
	@tracked mkpWidgets = [];

	@tracked selectedWidget;
	@tracked widgetsScrollContainer;

	/**
	 * Adds widget to respective Widgets Array.
	 *
	 * @public
	 * @method addtoWidgets
	 * @param widgetId {String}
	 * @param mkpApp {Boolean}
	**/
	addtoWidgets(widgetId, mkpApp) {
		if(mkpApp) {
			this.mkpWidgets = [...new Set([...this.mkpWidgets, widgetId])];
		} else {
			this.applicationWidgets = [...new Set([...this.applicationWidgets, widgetId])];
		}
	}

	/**
	 * Triggers events (openWidget/openAppWidget) to default and application widgets
	 * in the widget sidebar component.
	 *
	 * @public
	 * @method triggerWidgetIcon
	 * @param widget {Object}
	**/
	triggerWidgetIcon(widget) {
		let { id, widgetId, mkpApp, parentWidgetId, isAccordion } = widget;
		if(mkpApp || this.applicationWidgets.includes(id)) {
			if(parentWidgetId) {
				sendEvent(this, `${parentWidgetId}Trigger`, [id]);
			} else {
				if(mkpApp) {
					this.scrollToWidget(`${id}MkpWidget`, true);
				} else {
					this.scrollToWidget(widgetId, true);
				}
			}
		} else {
			// Default Widgets comes here
			if(id === REQ_INFO) {
				sendEvent(this, `${id}Trigger`, [id]);
			} else {
				this.scrollToWidget(widgetId, isAccordion);
			}
		}
	}

	/**
	 * Scrolls to the top of the widget in the widgets container.
	 *
	 * @public
	 * @method scrollToWidget
	 * @param widgetContainerId {String}
	 * @param isAccordion {Boolean}
	**/
	scrollToWidget(widgetContainerId, isAccordion) {
		var myElement = document.getElementById(widgetContainerId);
		var isExpanded = null;

		if(myElement) {
			// Open widget if its accordion
			if(isAccordion) {
				isExpanded = myElement.querySelector('.ui-accordion-item-expanded');
				const accordionBtn = myElement.querySelector('button');
				if (!isExpanded) accordionBtn.click();
			}

			if(!isAccordion || (isAccordion && isExpanded)) {
				// Scroll to widget after 300ms , animation to open accordion takes 200ms
				run.later(() => {
					// If UI is split screen or lesser resolution (than threshold) - scroll would be using scrollIntoView.
					if(this.widgetsScrollContainer && window.innerWidth > SCROLL_CONT_THRESHOLD) {
						const scrollElement = document.getElementById(this.widgetsScrollContainer);
						if (scrollElement) {
							scrollElement.scrollTop = myElement.offsetTop - 8;
						}
					} else {
						myElement.scrollIntoView({ behavior: "smooth" });
					}
				}, 300)
			}

			// Add border
			myElement.classList.add("selected-widget-border");

			// Removes selected class from previously clicked widget.
			if(this.selectedWidget && this.selectedWidget !== widgetContainerId) {
				var oldElement = document.getElementById(this.selectedWidget);
				oldElement?.classList.remove("selected-widget-border");
				this.selectedWidget = widgetContainerId;
			}
		}
	}

	/**
	 * Sets Initial widget selected during page load.
	 *
	 * @public
	 * @method initSelectedWidget
	 * @param widgetContainerId {String}
	 * @param widgetsScrollContainer {String}
	**/
	initSelectedWidget(widgetContainerId, widgetsScrollContainer) {
		widgetContainerId && (this.selectedWidget = widgetContainerId);
		widgetsScrollContainer && (this.widgetsScrollContainer = widgetsScrollContainer);
	}

	/**
	 * Resets all 3 types of widgets during sidebar destroy event.
	 * 
	 * @public
	 * @method resetSidebarWidgets
	**/
	resetSidebarWidgets() {
		this.mkpWidgets && (this.mkpWidgets = []);
		this.applicationWidgets && (this.applicationWidgets = []);
		this.selectedWidget = null;
		this.widgetsScrollContainer = null;
	}

	/**
	 *
	 * @param {HTMLElement} targetElem elem on which scroll need to be observed
	 * @param {number} timeout after scroll done, promise resolve in {timeout} value
	 * @param {number} initialDelay if elem already scrolled, promise resolve with this {delay} value
	 * @returns Promise, which resolve when scroll event complete on given elem
	*/
	onScrollEnd(targetElem, timeout=50, initialDelay=OPEN_DROPDOWN_DELAY) {
		let isScrolling;
		return new Promise(resolve => {
			isScrolling = run.later(resolve, initialDelay); // if already scrolled, this will resolve;

			targetElem?.addEventListener('scroll', scrollCallback, false);

			// methods
			function scrollCallback() {
				if (isScrolling) {
					run.cancel(isScrolling);
				}
				isScrolling = run.later(resolvePromise, timeout);
			}

			function resolvePromise() {
				resolve();
				targetElem?.removeEventListener('scroll', scrollCallback, false);
			}
		})
	}
}

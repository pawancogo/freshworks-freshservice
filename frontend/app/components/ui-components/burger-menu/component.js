import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { run, cancel } from '@ember/runloop';
/*

	Description:
		Renders burger menu in header.
		Add class "menuitem" for the the list of items to get keyboard navigation and accessibility compliance

		* params

			@triggerTextId
			* String
			* Id for the text element (h1 or span) inside the button which can be used for EmberWormhole

			@triggerText
			* String
			* Text to show inside the trigger button

			@renderInBody
			* Boolean
			* Default value: false
			* Pass true to render anywhere else

			@hideBurgerIcon
			* Boolean
			* Default value: false
			* Pass true to hide the burger menu icon

			@customClass
			* String
			* Custom class name for the elements

			@closeCallback
			* Function
			* Function to call back when the menu closes

*/
export default class UiComponentsBurgerMenuComponent extends Component {
	skipList = this.args.skipList || ['INPUT']

	// Animation related properties
	animateEffectClass = 'slide-from-left';
	animationDuration = 200;
	animationHelper = null;

	// on-outside-click modifier parameter: excluderSelector
	closeOnClickSelector = '.burger-menu-container .menuitem:not(.disable-close-menu)';
	menuItemSelector = this.args.menuItemSelector || '.menuitem:not(.disabled)';

	@tracked
	listOpen = false;

	@tracked
	listAvailableInDOM = false;

	removeAfterAnimation() {
		this.animationHelper = run.later(() => {
			this.listAvailableInDOM = false
		}, this.animationDuration);
	}

	addListToDOM() {
		cancel(this.animationHelper);
		this.listAvailableInDOM = true;
	}

	getPreviousMenuItem(currItem) {
		let menuItemsList = this.menuListContainer.querySelectorAll(this.menuItemSelector);
		let prevElemIndex = menuItemsList.length - 1;

		menuItemsList && menuItemsList.forEach((menuItem, i) => {
			if(menuItem === currItem && i > 0)
				prevElemIndex = (i-1);
		});

		return menuItemsList[prevElemIndex];
	}

	getNextMenuItem(currItem) {
		let menuItemsList = this.menuListContainer.querySelectorAll(this.menuItemSelector);
		let nextElemIndex = 0;

		menuItemsList && menuItemsList.forEach((menuItem, i) => {
			if(menuItem === currItem && i < (menuItemsList.length-1))
				nextElemIndex = i+1;
		});

		return menuItemsList[nextElemIndex];
	}

	@action
	updateFocus(element) {
		this.menuListContainer = element;
		if(this.args.focusItem) {
			element.querySelector(this.args.focusItem)?.focus();
		} else {
			element.querySelector(this.menuItemSelector)?.focus();
		}
		window?.DynamicBannerUtils?.updateBannerCache?.();
	}

	@action
	moveUp(e) {
		if(this.menuListContainer.contains(e.target) && !this.skipList.includes(e.target.nodeName)) {
			let prevElem = this.getPreviousMenuItem(document.activeElement);
			prevElem && prevElem.focus();
			e.preventDefault();
		}
	}

	@action
	moveDown(e) {
		if(this.menuListContainer.contains(e.target) && !this.skipList.includes(e.target.nodeName)) {
			let nextElem = this.getNextMenuItem(document.activeElement);
			nextElem && nextElem.focus();
			e.preventDefault();
		}
	}

	@action
	toggleMenuList() {
		this.listOpen = !this.listOpen;
		this.listOpen ? this.addListToDOM() : this.removeAfterAnimation();
	}

	@action
	closeMenu(shouldFocusTrigger) {
		if(this.listOpen) {
			this.listOpen = false;
			let trigger = this.menuListContainer.parentElement.querySelector('.menu-trigger');
			shouldFocusTrigger && trigger && trigger.focus();
			this.removeAfterAnimation();
			this.args?.closeCallback?.();
		}
	}

	@action
	didInsert(element) {
		if(window.keyboardUser) {
			element.focus();
		}
	}
}

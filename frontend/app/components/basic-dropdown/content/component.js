import Content from 'ember-basic-dropdown/components/basic-dropdown/content';
import classic from 'ember-classic-decorator';
import { run } from '@ember/runloop';

/**

	Overriding the BasicDropdown content component inside the addon to support Accessibility

	@menuItemSelector
		CSS selector to identify the menu items for keyboard navigation
		Default Value: '[role="menuitem"]'

	TODO: Implement vertical position update based on the trigger position in the viewport
*/

@classic
export default class extends Content {

	menuItemSelector = '[role="menuitem"]';
	isA11yNavEnabled = true;
	focusOnOpen = true;

	constructor() {
		super(...arguments);
		this.keyboardAccess = this.keyboardAccess.bind(this);
	}

	open() {
		super.open();
		run.next(() => {
			/* Role is added via javascript as the current version of basicdropdown does not support
				html attributes from temlate (...attributes) */
			this.role && this.dropdownElement?.setAttribute('role', this.role);
			this.focusOnOpen && this.dropdownElement?.querySelector(this.menuItemSelector)?.focus();
		});
		this.dropdownElement?.addEventListener('keydown', this.keyboardAccess);
	}

	close() {
		this.dropdownElement?.removeEventListener('keydown', this.keyboardAccess);
		super.close();
	}

	// TODO: Move this from eventListener to common mixin
	keyboardAccess(ev) {
		if(!this.isA11yNavEnabled) {
			return;
		}

		if(typeof this[`on${ev.code}`] === 'function') {
			ev.preventDefault();
			this[`on${ev.code}`](ev);
		}
	}

	onArrowDown(e) {
		if(this.dropdownElement.contains(e.target)) {
			this.getNextMenuItem(document.activeElement)?.focus();
			e.preventDefault();
		}
	}

	onArrowUp(e) {
		if(this.dropdownElement.contains(e.target)) {
			this.getPreviousMenuItem(document.activeElement)?.focus()
			e.preventDefault();
		}
	}

	onArrowLeft(e) {
		this.onArrowUp(e);
	}

	onArrowRight(e) {
		this.onArrowDown(e);
	}

	onEscape() {
		this.dropdown.actions.close();
		this.elementToFocusNext?.focus();
	}

	onTab(e) {
		let menuItemsList = this.dropdownElement.querySelectorAll(this.menuItemSelector);
		let currentItem = document.activeElement;

		if(e.shiftKey) {
			(menuItemsList[0] === currentItem) ? this.onEscape() : this.onArrowUp(e);
			return;
		}

		(menuItemsList[menuItemsList.length - 1] === currentItem) ? this.onEscape() : this.onArrowDown(e);
	}

	getPreviousMenuItem(currItem) {
		let menuItemsList = this.dropdownElement.querySelectorAll(this.menuItemSelector);
		let prevElemIndex = menuItemsList.length - 1;

		menuItemsList && menuItemsList.forEach((menuItem, i) => {
			if(menuItem === currItem && i > 0)
				prevElemIndex = (i-1);
		});

		return menuItemsList[prevElemIndex];
	}

	getNextMenuItem(currItem) {
		let menuItemsList = this.dropdownElement.querySelectorAll(this.menuItemSelector);
		let nextElemIndex = 0;

		menuItemsList && menuItemsList.forEach((menuItem, i) => {
			if(menuItem === currItem && i < (menuItemsList.length-1))
				nextElemIndex = i+1;
		});

		return menuItemsList[nextElemIndex];
	}

}

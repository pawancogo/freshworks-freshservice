import Component from '@glimmer/component';
import { action } from '@ember/object';
import AllyUtils from 'freshservice/utils/ally-utils';
import keyStrokes from "freshservice/constants/keyboard-code-enums";

export default class UiComponentsTabsNavCheckboxComponent extends Component {
	activeClass = 'active';

	get activeCheck() {
		return this.args.activeId === this.args.paneId;
	}

	@action
	initializeTabIndex(element) {
		if (!this.activeCheck) {
			element.tabIndex = '-1';
		}
	}

	@action
	setTabCheckboxElm(element) {
		this.tabCheckboxElm = element;
	}

	@action
	handleTabClick(event) {
		this.args.item.callbackFn?.(this.args.item.elementId, 'tabSelected', true);
		this.selectTabAction(event);		
		//instead of re-rendering the component we manipulate the checkbox state. Rerendeing makes the img flickering while updating the checkbox state
		this.args.item.tabEditable && (this.tabCheckboxElm.checked = true);		
	}

	@action
	selectTabAction(event) {
		this.args.selectAction(this.args.paneId, this.args.item.disableTab, event);

		//adding & removing tabIndex for tabs
		let tabs = document.querySelectorAll('.cust_tabs__item');
		tabs.forEach(tab => {
			if (tab.className.includes('active')) {
				tab.removeAttribute('tabIndex');
				tab.parentElement.querySelector('.tabs__checkbox').removeAttribute('tabIndex');
			} else {
				tab.tabIndex = '-1';
				tab.parentElement.querySelector('.tabs__checkbox').tabIndex = '-1';
			}
		});
	}

	@action
	handleTabKeyPress(event) {
		let tabElements = document.querySelectorAll('.cust_tabs__item');
		let item = null;

		if (event.keyCode === keyStrokes.LEFT_ARROW) {
			event.stopImmediatePropagation();
			event.preventDefault();
			item = AllyUtils.getPrevItem(document.activeElement, tabElements);
			item && item.focus();
		}

		if (event.keyCode === keyStrokes.RIGHT_ARROW) {
			event.stopImmediatePropagation();
			event.preventDefault();
			item = AllyUtils.getNextItem(document.activeElement, tabElements);
			item && item.focus();
		}
	}

	@action
	handleCheckboxChange(event) { 
		this.args.item.callbackFn?.(this.args.item.elementId, 'tabSelected', event.target.checked);
		this.selectTabAction(event);		
	}
}
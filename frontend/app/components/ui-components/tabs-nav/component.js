import Component from '@glimmer/component';
import { action } from '@ember/object';

import keyStrokes from "freshservice/constants/keyboard-code-enums";
import AllyUtils from 'freshservice/utils/ally-utils';
export default class TabNav extends Component {
	activeClass = 'active';
	get activeCheck() {
		return this.args.activeId === this.args.paneId;
	}

	@action
	initializeTabIndex(element) {
		if(!this.activeCheck){
			element.tabIndex = '-1';
		}
	}

	@action
	handleTabClick(event){
		this.args.selectAction(this.args.paneId, this.args.disableTab, event);

		//adding & removing tabIndex for tabs
		let tabs = document.querySelectorAll('.tabs__item');
		tabs.forEach(tab => {
			if(tab.className.includes('active')) {
				tab.removeAttribute('tabIndex');
			} else {
				tab.tabIndex = '-1';
			}
		})
	}

	@action
	handleTabKeyPress(event) {
		let tabElements = document.querySelectorAll('.tabs__item');
		let item = null;

		if(event.keyCode === keyStrokes.LEFT_ARROW) {
			event.stopImmediatePropagation();
			event.preventDefault();
			item = AllyUtils.getPrevItem(document.activeElement, tabElements);
			item && item.focus();
		}

		if(event.keyCode === keyStrokes.RIGHT_ARROW) {
			event.stopImmediatePropagation();
			event.preventDefault();
			item = AllyUtils.getNextItem(document.activeElement, tabElements);
			item && item.focus();
		}
	}
}

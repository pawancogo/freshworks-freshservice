import Service, { inject as service } from '@ember/service';

import { keyResponder, onKey } from 'ember-keyboard';
import {
	PRIMARY_KEYS,
	MODULE_SHORTCUT_MAPPING,
} from 'freshservice/constants/keyboard-shortcut-trap';
import { isModalActive } from 'freshservice/utils/common';

@keyResponder
export default class GotoTabShortcutsService extends Service {
	@service currentUser;
	@service router;

	// Default getter required by the add-on
	get keyboardActivated() {
		return this.currentUser.preferences.shortcuts_enabled && !isModalActive(); 
	}

	@onKey(PRIMARY_KEYS.SEARCH)
	shortcutSearch() {
		// console.log('search');
	}

	@onKey(PRIMARY_KEYS.KEYG)
	gotoTab() {
		let map = {},
			setFlag = true;
		onkeydown = (e) => {
			map[e.key] = e.type === 'keydown';
			// eslint-disable-next-line no-unused-vars
			for (let key in map) {
				if (setFlag && key in MODULE_SHORTCUT_MAPPING) {
					this.routeTransitionUrl(MODULE_SHORTCUT_MAPPING[key]);
				}
			}
			setTimeout(() => (setFlag = false), 1000);
		};
		onkeyup = () => (map = {});
	}

	routeTransitionUrl(/*url*/) {
		// console.log(url);
		// this.router.transitionTo(url);
	}
}

import Service, { inject as service } from '@ember/service';
import { keyResponder, onKey } from 'ember-keyboard';
import {
	MODIFIER_KEYS,
	TABLE_SHORTCUTS,
	commonPreventElems
} from 'freshservice/constants/keyboard-shortcut-trap';
import { isModalActive } from 'freshservice/utils/common';
import { canKeyBubbleUp } from 'freshservice/utils/keyboard-shortcuts';

@keyResponder
export default class ClientDetailsShortcutsService extends Service {
	@service currentUser;

	_context;

	// keyResponder will use getter keyboardActivated, to enable / disable shortcuts
	get keyboardActivated() {
		return this.currentUser?.preferences?.shortcuts_enabled && !isModalActive();
	}

	/**
	 * To be called explicitly on parent component's  'constructor`' to set callback context
	 * @param {any} cxt
	 * (getter is unnecessary and intentionally skipped)
	 */
	set context(cxt) {
		this._context = {...(this._context ?? {}), ...cxt };
	}

	constructor() {
		super(...arguments);

		this.canBubbleUp = canKeyBubbleUp({elemQuery: commonPreventElems});
	}

	@onKey(`${MODIFIER_KEYS.ALT}+${TABLE_SHORTCUTS.ARROW_LEFT}`)
	navigatePrevPage(e) {
		this._context && this.canBubbleUp(e) && this._context?.navigatePrevPage();
	}

	@onKey(`${MODIFIER_KEYS.ALT}+${TABLE_SHORTCUTS.ARROW_RIGHT}`)
	navigateNextPage(e) {
		this._context && this.canBubbleUp(e) && this._context?.navigateNextPage();
	}
}

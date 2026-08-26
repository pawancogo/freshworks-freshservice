import Service, { inject as service } from '@ember/service';
import { keyResponder, onKey } from 'ember-keyboard';

import { MODIFIER_KEYS } from 'freshservice/constants/keyboard-shortcut-trap';

@keyResponder
export default class CtrlEnterService extends Service {
	@service currentUser;

	_container;
	_submitBtnSelector;
	_saveCallback;
	_isInitialized;

	// Default getter required by the add-on
	get keyboardActivated() {
		return this.currentUser.preferences?.shortcuts_enabled;
	}

	// To be called explicitly on component 'willDestroy'
	unInitialize() {
		this._container = null;
		this._submitBtnSelector = null;
		this._saveCallback = null;
		this._isInitialized = false;
	}

	// This has to be called from focusin event of form or the div container to which we wanted to add the ctrl+enter support so that it will overide legacy code and also works when switches between multiple forms
	initialize(options) {
		this._isInitialized = true;

		this._container = options.container;
		this._submitBtnSelector = options.submitBtnSelector;
		this._saveCallback = options.saveCallback;

		// Prevent legacy code from triggering form submit event from 'javascripts/plugins/mousetrap/shortcut.js'
		window.jQuery?.('body')?.removeData('current-active-form');
	}

	@onKey(`${MODIFIER_KEYS.CMD}+${MODIFIER_KEYS.RETURN}`)
	saveOrUpdate(e) {
		if (this._isInitialized) {
			if (e.target?.closest(this._container) !== null) {
				e.preventDefault();
				if (this._submitBtnSelector) {
					document.querySelector(this._submitBtnSelector)?.click();
				} else if (this._saveCallback) {
					this._saveCallback();
				} else {
					this.unInitialize();
				}
			} else {
				this.unInitialize();
			}
		}
	}
}

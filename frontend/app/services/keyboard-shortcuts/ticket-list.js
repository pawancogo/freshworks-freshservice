import Service, { inject as service } from '@ember/service';

import { keyResponder, onKey } from 'ember-keyboard';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';
import {
	MODIFIER_KEYS,
	TICKET_LIST,
	COMMON_SHORTCUTS
} from 'freshservice/constants/keyboard-shortcut-trap';
import { canKeyBubbleUp } from 'freshservice/utils/keyboard-shortcuts';
import { isModalActive } from 'freshservice/utils/common';

@keyResponder
export default class TicketListShortcutsService extends Service {
	@service currentUser;

	_context;

	// Default getter required by the add-on
	get keyboardActivated() {
		return this.currentUser.preferences.shortcuts_enabled && !isModalActive();
	}

	/**
	 * To be called explicitly on parent component's  'constructor`' to set callback context
	 * @param {any} cxt
	 * (getter is unnecessary and intentionally skipped)
	 */
	set context(cxt) {
		this._context = cxt;
	}

	constructor() {
		super(...arguments);

		this.canBubbleUp = canKeyBubbleUp({classNames: [
			'ember-basic-dropdown-trigger',
			'selected',
			'fr-view',
			'beta-feedback-msg-box',
			'redactor_editor',
			'none-option',
			'tabs__item__nav',
			'agent-group-item',
			'assign-btn',
			'status-option',
			'priority-option',
			'requester-card-wrapper',
			'subject-card-wrapper',
			'request-name',
			'recent_tickets',
			'copy-btn'
		]});
	}

	// To be called explicitly on component 'willDestroy'
	disable() {
		this.context = null;
	}

	@onKey(TICKET_LIST.SPAM)
	shortcutSpam(e) {
		this.currentUser.hasAbility("edit_ticket_properties") &&
		this._context && this.canBubbleUp(e) && this._context?.spamTicket();
		// console.log('mark ticket as spam');
	}

	@onKey(TICKET_LIST.CLOSE)
	shortcutClose(e) {
		this.currentUser.hasAbility("edit_ticket_properties") &&
		this._context && this.canBubbleUp(e) && this._context?.closeTicket();
		// console.log('close ticket');
	}

	// Expected key combo for close ticket without notification : Alt + ~
	// Since `Alt + ~` is not supported by the ember-keyboard addon,
	// using this catch-all hack to handle this case
	@onKey(`${MODIFIER_KEYS.ALT}+_all`)
	shortcutCloseAndSkipNotification() {
		let codes = [];
		onkeydown = (e) => {
			e.type === 'keydown' && codes.push(e.which || e.keyCode);

			// Alt + ~ ??
			if (
				codes[0] === keyStrokes.ALT &&
				codes[1] === keyStrokes.SHIFT &&
				codes[2] === keyStrokes.BACKQUOTE
			) {
				this.currentUser.hasAbility("edit_ticket_properties") &&
				this._context &&
					this.canBubbleUp(e) &&
					this._context?.closeTicketWithoutNotification();
				// console.log('close ticket + skip notifications');
			}
		};
		onkeyup = () => (codes = []);
	}

	@onKey(TICKET_LIST.REPLY)
	shortcutReply(e) {
		this._context && this.canBubbleUp(e) && this._context?.replyTicket();
		// console.log('reply');
	}

	@onKey(TICKET_LIST.FORWARD)
	shortcutForward(e) {
		this._context && this.canBubbleUp(e) && this._context?.forwardTicket();
		// console.log('forward');
	}

	@onKey(COMMON_SHORTCUTS.UNDO)
	shortcutUndo(e) {
		this._context && this.canBubbleUp(e) && this._context?.undoAction();
	}
}

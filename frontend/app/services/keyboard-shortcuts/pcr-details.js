import Service, { inject as service } from '@ember/service';

import { keyResponder, onKey } from 'ember-keyboard';

import { canKeyBubbleUp } from 'freshservice/utils/keyboard-shortcuts';
import { isModalActive } from 'freshservice/utils/common';
import { COMMON_SHORTCUTS, MODULE_VIEW, MODIFIER_KEYS, commonPreventElems, TABLE_SHORTCUTS } from 'freshservice/constants/keyboard-shortcut-trap';

@keyResponder
export default class PcrDetailsShortcutsService extends Service {
	@service currentUser;

	_context;

	// keyResponder will use getter keyboardActivated, to enable / disable shortcuts
	get keyboardActivated() {
		return this.currentUser.preferences.shortcuts_enabled && !isModalActive();
	}

	/**
	 * To be called explicitly on parent component's 'constructor`' to set callback context
	 * @param {any} cxt
	 * (getter is unnecessary and intentionally skipped)
	 */
	set context(cxt) {
		this._context = { ...(this._context ?? {}), ...cxt };
	}

	constructor() {
		super(...arguments);

		this.canBubbleUp = canKeyBubbleUp({ elemQuery: commonPreventElems });
	}

	// To be called explicitly on component 'willDestroy'
	disable() {
		this._context = null;
	}
	resetContext = this.disable;

	/* ----  'n': Add Note  ---- */
	@onKey(COMMON_SHORTCUTS.NOTE)
	shortcutAddNote(e) {
		this._context && this.canBubbleUp(e) && this._context?.addNote?.();
	}

	/* ----  't': Add Task  ---- */
	@onKey(COMMON_SHORTCUTS.TASK)
	shortcutAddTask(e) {
		this._context && this.canBubbleUp(e) && this._context?.addTask?.();
	}

	/* ----  'w': Add watcher  ---- */
	@onKey(MODULE_VIEW.TOGGLE_WATCHER)
	shortcutToggleWatcher(e) {
		if (e.shiftKey || e.ctrlKey || e.altKey) return;

		this._context && this.canBubbleUp(e) && this._context?.toggleWatcher();
	}

	/* ----  'W': Add watcher  ---- */
	@onKey(MODULE_VIEW.TOGGLE_WATCHER_CAPITAL)
	shortcutToggleWatcherCapital(e) {
		this.shortcutToggleWatcher(e)
	}

	/* ----  'Shift + w': Toggle watcher  ---- */
	@onKey(`${MODIFIER_KEYS.SHIFT}+${MODULE_VIEW.TOGGLE_WATCHER}`)
	shortcutSelectWatcher(e) {
		this._context && this.canBubbleUp(e) && this._context?.selectWatcher();
	}

	/* ----  'm': Add Time  ---- */
	@onKey(MODULE_VIEW.ADD_TIME)
	shortcutAddTimeForm(e) {
		this._context && this.canBubbleUp(e) && this._context?.openAddTimeForm?.();
	}

	/* ----  'M': Add Time  ---- */
	@onKey(MODULE_VIEW.ADD_TIME_CAPITAL)
	shortcutAddTimeCapital(e) {
		this.shortcutAddTimeForm(e);
	}

	/* ----  'p': Focus Properties  ---- */
	@onKey(MODULE_VIEW.PROPERTIES)
	shortcutsOpenProperties(e) {
		this._context && this.canBubbleUp(e) && this._context?.focusProperties?.();
	}

	/* ----  'P': Focus Properties  ---- */
	@onKey(MODULE_VIEW.PROPERTIES_CAPITAL)
	shortcutsOpenPropertiesCapital(e) {
		this.shortcutsOpenProperties(e);
	}

	/* ----  'ESC': Escape action  ---- */
	@onKey(MODULE_VIEW.ESCAPE)
	shortcutEscape() {
		if (this._context?.isWatcherSectionVisible?.()) {
			this._context?.closeWatcher?.();
		}
	}

	@onKey(`${MODIFIER_KEYS.ALT}+${TABLE_SHORTCUTS.ARROW_LEFT}`)
	navigatePrevPage(e) {
		this._context && this.canBubbleUp(e) && this._context?.navigatePrevPage();
	}

	@onKey(`${MODIFIER_KEYS.ALT}+${TABLE_SHORTCUTS.ARROW_RIGHT}`)
	navigateNextPage(e) {
		this._context && this.canBubbleUp(e) && this._context?.navigateNextPage();
	}

	/**
	 * @public
	 */
	quickActionAddTimeCB() {
		this._context?.openAddTimeForm?.();
	}
}

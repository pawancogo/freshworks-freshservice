import Service, { inject as service } from '@ember/service';

import { keyResponder, onKey } from 'ember-keyboard';
import {
	COMMON_SHORTCUTS,
	PRIMARY_KEYS,
} from 'freshservice/constants/keyboard-shortcut-trap';
import { MODULE_LIST } from 'freshservice/constants/keyboard-shortcut-trap';
import { isModalActive } from 'freshservice/utils/common';
import { canKeyBubbleUp } from 'freshservice/utils/keyboard-shortcuts';

// Common shortcuts - Applicable for TCPR module list pages
@keyResponder
export default class TPCRShortcutsService extends Service {
	@service currentUser;
	@service router;

	_context = {};
	setKeyG = false;

	constructor() {
		super(...arguments);
		this.canBubbleUp = canKeyBubbleUp({
			classNames: [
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
				'copy-btn',
				'module-table-header-checkbox',
				'freeze-column',
				'frozen-column',
				'remove-column',
				'drag-column',
				'drag-column-list',
				'module-view-list-trigger',
				'star-view', 'starred-view'
			]});
	}

	// Default getter required by the add-on
	get keyboardActivated() {
		return this.currentUser.preferences.shortcuts_enabled
			&& !isModalActive();
	}

	/**
	 * To be called explicitly on parent component's  'constructor`' to set callback context
	 * @param module : string (module route name)
	 */
	setModuleContext(module, cxt) {
		this._context[module] = cxt;
	}

	resetModuleContext(module) {
		this._context[module] = null;
	}

	getCurrentModuleContext() {
		const currentModule = this.router.currentRouteName?.split('.')[0];
		return currentModule && this._context && this._context[currentModule];
	}

	@onKey(MODULE_LIST.SPACE)
	shortcutHoverCard(e) {
		const currentModuleContext = this.getCurrentModuleContext();
		currentModuleContext && this.canBubbleUp(e) && currentModuleContext.showHoverCard(e);
	}

	@onKey(COMMON_SHORTCUTS.NOTE)
	shortcutNote(e) {
		const currentModuleContext = this.getCurrentModuleContext();
		currentModuleContext && this.canBubbleUp(e) && currentModuleContext.addNote();
	}

	// Filtering out 'g'+'t' (goto tickets) key combo
	@onKey(COMMON_SHORTCUTS.TASK)
	@onKey(PRIMARY_KEYS.KEYG)
	shortcutNoteTask(e) {
		const currentModuleContext = this.getCurrentModuleContext();
		if (!currentModuleContext) {
			return;
		}
		if (this.canBubbleUp(e)) {
			if (e.key === `${PRIMARY_KEYS.KEYG}`) {
				this.setKeyG = true;
			}
			if (!this.setKeyG) {
				currentModuleContext.addTask();
			}
			setTimeout(() => (this.setKeyG = false), 1000);
		}
	}

	@onKey(COMMON_SHORTCUTS.DELETE)
	shortcutDelete(e) {
		const currentModuleContext = this.getCurrentModuleContext();
		// this shortcut will call delete action of the particular highlighted row entity ('ticket', 'problem', 'change', 'release')
		currentModuleContext && this.canBubbleUp(e) && currentModuleContext.deleteEntity();
	}

	@onKey(COMMON_SHORTCUTS.PICKUP)
	shortcutPickup(e) {
		const currentModuleContext = this.getCurrentModuleContext();
		// this shortcut will call pickup action of the particular highlighted row entity ('ticket', 'problem', 'change', 'release')
		currentModuleContext && this.canBubbleUp(e) && currentModuleContext.pickupEntity();
	}
}

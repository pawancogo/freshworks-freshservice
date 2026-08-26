import Service, { inject as service } from '@ember/service';
import { later } from '@ember/runloop';
import { keyResponder, onKey } from 'ember-keyboard';
import { MODIFIER_KEYS, TABLE_SHORTCUTS } from 'freshservice/constants/keyboard-shortcut-trap';
import { canKeyBubbleUp } from 'freshservice/utils/keyboard-shortcuts';
import { isModalActive } from 'freshservice/utils/common';

const columnCustomizerClasses = [
	'module-table-selection-headers',
	'module-table-header-checkbox',
	'module-table-selected-header',
];

@keyResponder
export default class TableShortcutsService extends Service {
	@service currentUser;

	_context;

	// Default getter required by the add-on
	get keyboardActivated() {
		return this.currentUser.preferences?.shortcuts_enabled && !isModalActive();
	}

	/**
	 * To be called explicitly on parent component's 'constructor`' to set callback context
	 * @param {any} cxt
	 * (getter is unnecessary and intentionally skipped)
	 */
	set context(cxt) {
		this._context = cxt;
	}

	constructor() {
		super(...arguments);

		this.canBubbleUp = canKeyBubbleUp({
			classNames: [
			'sort-option', 'ember-basic-dropdown-trigger',
			'none-option', 'selected', 'tabs__item__nav',
			'agent-group-item', 'assign-btn', 'exec-btn',
			'execute-btn', 'status-option', 'priority-option',
			'bulk-action-btn', 'fr-view', 'requester-card-wrapper',
			'subject-card-wrapper', 'request-name', 'recent_tickets',
			'copy-btn', 'note_btn', 'reply_btn', 'search-clear',
			'attach-files-btn', 'disable-shortcuts-trigger',
			'ui-accordion-header-trigger', 'refresh-notification-btn',
			'beta-feedback-msg-box', 
			'redactor_editor', 'pagination__link', 'page-nav-btn', 'table-export-btn',
			'module-table-header-checkbox', 'freeze-column', 'frozen-column',
			'remove-column', 'drag-column', 'drag-column-list', 'view-list-link', 'module-view-list-trigger',
			'star-view', 'starred-view', 'module-view-query-form-submit', 
			'button-group-toggler-btn', 'fieldsInputEle',
			'btn-delete-condition', 'btn-add-condition', 'module-adv-view-query-form-submit', 'fs-multiple-option-text'
		]});
	}

	// To be called explicitly on component 'willDestroy'
	disable() {
		this.context = null;
	}

	@onKey(`${MODIFIER_KEYS.ALT}+${TABLE_SHORTCUTS.ARROW_LEFT}`)
	navigatePrevPage(e) {
		this._context && this.canBubbleUp(e) && this._context?.prevPage(-1);
	}

	@onKey(`${MODIFIER_KEYS.ALT}+${TABLE_SHORTCUTS.ARROW_RIGHT}`)
	navigateNextPage(e) {
		this._context && this.canBubbleUp(e) && this._context?.nextPage(1);
	}

	@onKey(TABLE_SHORTCUTS.KEYK)
	@onKey(TABLE_SHORTCUTS.ARROW_UP)
	showPrevTicket(e) {
		this._context &&
			this.canBubbleUp(e, columnCustomizerClasses) &&
				this.scrollTable(window.pageYOffset - this.getRowHeight()) &&
					this._context?.prevRow();
	}

	@onKey(TABLE_SHORTCUTS.KEYJ)
	@onKey(TABLE_SHORTCUTS.ARROW_DOWN)
	showNextTicket(e) {
		this._context &&
			this.canBubbleUp(e, columnCustomizerClasses) &&
				this.scrollTable(window.pageYOffset + this.getRowHeight()) &&
					this._context?.nextRow();
	}

	@onKey(MODIFIER_KEYS.RETURN)
	shortcutEnter(e) {
		// Skip this shortcut, when active tab focus is in pagination bar and user hits enter
		this._context &&
			this.canBubbleUp(e, { classNames: ['pagination__link', 'page-nav-btn'] }) &&
			this._context?.viewActiveRow();
	}

	@onKey(TABLE_SHORTCUTS.SELECT)
	selectATicket(e) {
		this._context && this.canBubbleUp(e) && this._context?.selectARow();
	}

	@onKey(`${MODIFIER_KEYS.SHIFT}+${TABLE_SHORTCUTS.SELECT}`)
	selectAllTicket(e) {
		this._context && this.canBubbleUp(e) && this._context?.selectAllRow();
	}

	scrollTable(offsetValue) {
		later(()=> {
			window.scrollTo({
			  top: offsetValue,
			  left: 0,
			  behavior: 'smooth'
			});
		});
		return true;
	}

	getRowHeight() {
		// compact and default view scroll height
		return document.querySelector("#ember-table-component tbody td")?.offsetHeight || 0;
	}
}

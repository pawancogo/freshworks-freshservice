import Service, { inject as service } from '@ember/service';
import { keyResponder, onKey } from 'ember-keyboard';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';
import {
	COMMON_SHORTCUTS,
	MODIFIER_KEYS,
	TICKET_LIST,
	TICKET_VIEW,
	TABLE_SHORTCUTS,
	commonPreventElems
} from 'freshservice/constants/keyboard-shortcut-trap';
import { canKeyBubbleUp } from 'freshservice/utils/keyboard-shortcuts';
import { isModalActive, isReactModalActive } from 'freshservice/utils/common';
import { action } from '@ember/object';

@keyResponder
export default class TicketDetailsShortcutsService extends Service {
	@service currentUser;

	_context;

	// keyResponder will use getter keyboardActivated, to enable / disable shortcuts
	get keyboardActivated() {
		return this.currentUser.preferences.shortcuts_enabled && !isModalActive() && !isReactModalActive();
	}

	@action
	canEditTicketProperties(ticketModel) {
		return !ticketModel.archived && this.currentUser.hasScopedAbilities(["edit_ticket_properties"], ticketModel)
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

	@onKey(COMMON_SHORTCUTS.NOTE_CAPITAL)
	shortcutNoteCapital(e) {
		this.shortcutNote(e)
	}
	@onKey(TICKET_LIST.REPLY_CAPITAL)
	shortcutReplyCapital(e) {
		this.shortcutReply(e)
	}

	@onKey(TICKET_LIST.FORWARD_CAPITAL)
	shortcutForwardCapital(e) {
		this.shortcutForward(e)
	}

	@onKey(TICKET_VIEW.ADD_TIME_CAPITAL)
	shortcutAddTimeCapital(e) {
		this.shortcutAddTimeForm(e)
	}

	@onKey(TICKET_VIEW.SCENARIOS_CAPITAL)
	shortcutScenariosCapital(e) {
		this.shortcutScenarios(e)
	}

	@onKey(TICKET_VIEW.COLLABORATION_CAPITAL)
	shortcutCollaborationCapital(e) {
		this.shortcutCollaboration(e)
	}

	@onKey(TICKET_VIEW.PROPERTIES_CAPITAL)
	shortcutsOpenPropertiesCapital(e) {
		this.shortcutsOpenProperties(e)
	}

	// To be called explicitly on component 'willDestroy'
	disable() {
		this._context = null;
	}

	@onKey(TICKET_VIEW.EXPAND)
	shortcutExpand(e) {
		this._context && this.canBubbleUp(e) && this._context?.loadMoreConversations();
	}

	@onKey(TICKET_VIEW.PROPERTIES)
	shortcutsOpenProperties(e) {
		this._context && this.canBubbleUp(e) && this._context?.focusProperties();
	}

	@onKey(TICKET_VIEW.SCENARIOS)
	shortcutScenarios(e) {
		this._context && this.canBubbleUp(e) && this._context?.openScenarioModel();
	}

	@onKey(COMMON_SHORTCUTS.NOTE)
	shortcutNote(e) {
		this._context && this.canBubbleUp(e) && this._context?.addNote();
	}

	@onKey(COMMON_SHORTCUTS.TASK)
	shortcutAddTask(e) {
		this._context && this.canBubbleUp(e) && this._context?.addTask?.();
	}

	@onKey(TICKET_LIST.REPLY)
	shortcutReply(e) {
		this._context && this.canBubbleUp(e) && this._context?.replyTicket();
	}

	@onKey(TICKET_LIST.FORWARD)
	shortcutForward(e) {
		this._context && this.canBubbleUp(e) && this._context?.forwardTicket?.();
	}

	@onKey(`${MODIFIER_KEYS.CMD}+${MODIFIER_KEYS.ALT}+${MODIFIER_KEYS.RETURN}`)
	shortcutOpenSendDropdown() {
		this._context && this._context?.isEditorVisible?.()
		&& this._context?.openSendOptionsDropdown?.();
	}

	@onKey(TICKET_VIEW.TOGGLE_WATCHER_CAPITAL)
	shortcutToggleWatcherCapital(e) {
		this.shortcutToggleWatcher(e)
	}

	@onKey(TICKET_VIEW.TOGGLE_WATCHER)
	shortcutToggleWatcher(e) {
		if (e.shiftKey || e.ctrlKey || e.altKey) return;

		this._context && this.canBubbleUp(e) && this._context?.toggleWatcher();
	}

	@onKey(`${MODIFIER_KEYS.SHIFT}+${TICKET_VIEW.TOGGLE_WATCHER}`)
	shortcutSelectWatcher(e) {
		this._context && this.canBubbleUp(e) && this._context?.selectWatcher();
	}

	@onKey(TICKET_VIEW.ESCAPE)
	shortcutEscape() {
		if (this._context?.isAddTimeVisible?.()) {
			this._context?.closeAddTimeForm?.();
		} else if (this._context?.isScenarioModelVisible?.()) {
			this._context?.closeScenarioModel?.();
		} else if (this._context?.isWatcherSectionVisible?.()) {
			this._context?.closeWatcher?.();
		} else if (this._context?.isSendOptionsOpen?.()) {
			this._context?.closeSendOptionsDropdown?.();
		} else if (this._context?.isEditorVisible?.()) {
			this._context?.closeCurrentEditor?.();
		} else if (this._context?.isSharePopoverOpen?.()) {
			this._context?.closeSharePopover?.();
		}
	}

	@onKey(TICKET_LIST.SPAM)
	shortcutMarkSpam(e) {
		if (this._context && (!this.canEditTicketProperties(this._context.ticketModel))) return;

		this._context && this.canBubbleUp(e) && this._context?.spamTicket();
	}

	@onKey(`${MODIFIER_KEYS.ALT}+${TABLE_SHORTCUTS.ARROW_LEFT}`)
	navigatePrevPage(e) {
		this._context && this.canBubbleUp(e) && this._context?.navigatePrevPage();
	}

	@onKey(`${MODIFIER_KEYS.ALT}+${TABLE_SHORTCUTS.ARROW_RIGHT}`)
	navigateNextPage(e) {
		this._context && this.canBubbleUp(e) && this._context?.navigateNextPage();
	}

	@onKey(COMMON_SHORTCUTS.DELETE)
	shortcutDelete(e) {
		this._context && this.canBubbleUp(e) && this._context?.deleteTicket();
	}

	@onKey(TICKET_VIEW.COLLABORATION)
	shortcutCollaboration(e) {
		this._context && this.canBubbleUp(e) && this._context?.openCollaboration();
	}

	@onKey(TICKET_VIEW.ACTIVITIES)
	shortcutActivitiesToggle(e) {
		this._context && this.canBubbleUp(e) && this._context?.showActivitiesToggle();
	}

	@onKey(TICKET_VIEW.ADD_TIME)
	shortcutAddTimeForm(e) {
		this._context && this.canBubbleUp(e) && this._context?.openAddTimeForm();
	}

	@onKey(TICKET_LIST.CLOSE)
	shortcutCloseTicket(e) {
		this._context && this.canEditTicketProperties(this._context.ticketModel) &&
		this.canBubbleUp(e) && this._context?.markTicketClose();
	}

	/** Expected key combo for close ticket without notification : Alt + ~
		Since `Alt + ~` is not supported by the ember-keyboard addon,
		using this catch-all hack to handle this case
		~, for close with notification
		alt + shift + ~ for silent close
	*/
	@onKey(`${MODIFIER_KEYS.ALT}+_all`)
	shortcutSilentTicketClose() {
		let codes = [];
		onkeydown = (e) => {
			e.type === 'keydown' && codes.push(e.which || e.keyCode);

			const [alt, shift, backquote] = codes;
			const altPressed = alt === keyStrokes.ALT;
			const shiftPressed = shift === keyStrokes.SHIFT;
			const backquotePressed = backquote === keyStrokes.BACKQUOTE;

			if (altPressed && shiftPressed && backquotePressed) {
				this._context &&
				this.canEditTicketProperties(this._context.ticketModel) &&
				this.canBubbleUp(e) &&
				this._context?.silentTicketClose({ disableNotification: true });

				codes = [];
			}
		};
		onkeyup = () => (codes = []);
	}

	quickActionAddTimeCB(modalTriggerId) {
		this._context?.openAddTimeForm(modalTriggerId);
	}

	@onKey(COMMON_SHORTCUTS.UNDO)
	shortcutUndo(e) {
		this._context && this.canBubbleUp(e) && this._context?.undoAction();
	}

	@onKey(COMMON_SHORTCUTS.PICKUP)
	shortcutPickup(e) {
		this._context && this.canBubbleUp(e) && this._context?.pickupEntity();
	}
}

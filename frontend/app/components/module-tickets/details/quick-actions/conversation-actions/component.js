import Component from "@glimmer/component";
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class ModuleTicketsDetailsQuickActionsConversationActionsComponent extends Component {
	@service conversation;
	@service marketplaceAdapter;
	@service currentUser;
	@service('keyboard-shortcuts.ticket-details') ticketDetailsShortcutsService;

	constructor() {
		super(...arguments);
		this.ticketDetailsShortcutsService.context = {
			replyTicket: () => {
				if (this.canReply) {
					this.openConversationEditor('reply');
				}
			},
			forwardTicket: () => {
				if (this.canForward) {
					this.openConversationEditor('forward');
				}
			},
			addNote: () => {
				if (this.canAddNote) {
					this.openConversationEditor('note');
				}
			},
		};
	}

	get ticketHasFromEmail() {
		return this.args.ticketModel.fromEmail;
	}

	get canReply() {
		return this.conversation.replyTicketPermission(this.args.ticketModel) && this.ticketHasFromEmail;
	}

	get canForward() {
		return this.conversation.forwardTicketPermission(this.args.ticketModel);
	}

	get canAddNote() {
		// if entity is shared, without the agent access, bypassing the marketplace app check
		return this.args.ticketModel.isSharedWithoutModuleAccess || !this.marketplaceAdapter.interfaceFormProperties[this.args.page]["note-hidden"];
	}

	get dropdownText() {
		return `fs.tickets.conversations.${this.canReply ? 'reply': 'forward'}`;
	}

	get isCopilotSidebarEnabled() {
		return this.currentUser.isCopilotSidebarEnabled(this.args.ticketModel);
	}

	@action
	openConversationEditor(editorName, dropdownElement) {
		// Params for Details tab.
		let params = {
			editorType: editorName,
			replaceOpenedEditor: true,
			parentType: "quick-actions"
		}
		this.args.showConversationEditor(params);

		// Close the dropdown.
		dropdownElement?.actions?.close();
	}
}

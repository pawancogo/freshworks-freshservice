import Component from '@glimmer/component';
import { inject as service } from "@ember/service";
import { EDITOR_LOCATIONS_MAP } from 'freshservice/constants/tickets/conversation';
import translatePaths from 'freshservice/utils/translate-path-value';
import { action } from '@ember/object';

const OPEN_STATUS_ID = 2;
export default class ModuleTicketsDetailsConversationActionsSendAndSetStatusComponent extends Component {
	@service currentUser;
	@service currentAccount;
	@service fetch;
	@service intl;
	@service moduleFields;
	@service('keyboard-shortcuts.ticket-details') ticketDetailsShortcutsService;
	@service conversation;

	constructor() {
		super(...arguments);
		translatePaths(EDITOR_LOCATIONS_MAP, this.intl);

		this.ticketDetailsShortcutsService.context = {
			openSendOptionsDropdown: () => {
				if (this.args.enableSubmit && this.showSendAndSetStatusOptions) {
					this.dropdown?.actions?.open();
					// when send dropdown open from editor, focus again move in editor, so moving back to dropdown elem with some delay
					setTimeout(() => document.querySelector('.send-and-set-item')?.focus());
				}
			},
			closeSendOptionsDropdown: () => this.dropdown?.actions?.close(),
			isSendOptionsOpen: () => !!document.querySelector('.send-and-set-item'), // send-dropdown-button class
		};
	}

	get sendAndSetAsOpts() {
		if (!this.currentAccount.hasTempFeature('show_open_status_for_send_and_set'))
			return this.conversation.sendAndSetAsOpts.filter((status) => status.id != OPEN_STATUS_ID)
		return this.conversation.sendAndSetAsOpts;
	}

	get editPermission() {
		return this.currentUser.hasScopedAbilities(['edit_ticket_properties'], this.args.ticketModel);
	}

	get btnLabel() {
		return this.args.fromConversationCard ? EDITOR_LOCATIONS_MAP["card"][this.args.editorType] : EDITOR_LOCATIONS_MAP["ticket"][this.args.editorType];
	}

	get editorType() {
		return this.args.editorType;
	}

	get dropdownTextPrefix() {
		return this.args.editorType === "reply" ? this.intl.t("fs.tickets.conversations.send_and_set_as") : this.intl.t("fs.tickets.conversations.add_and_set_as");
	}

	get deletedOrSpammedEntity() {
		return this.args.ticketModel?.deleted || this.args.ticketModel?.spam;
	}

	get showSendAndSetStatusOptions() {
		return this.editPermission 
			&& !this.deletedOrSpammedEntity 
			&& (this.editorType !== "forward") 
			&& (!this.args.fromConversationCard || (this.args.fromConversationCard && this.editorType === "reply")) 
			&& !this.currentAccount.hasTempFeature('hide_send_and_set_as')
			&& this.sendAndSetAsOpts.length;
	}

	@action
	setDropdown(dropdown) {
		this.dropdown = dropdown;
	}

}

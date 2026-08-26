import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { openLinksInNewTab, removeInlineStyle } from 'freshservice/utils/common';
import { CONV_CONTAINER_CLASS } from 'freshservice/constants/tickets/conversation';
import { LANGUAGES } from 'freshservice/constants/common/languages';

export default class ModuleTicketsDetailsConversationCardsReplyComponent extends Component {
	
	@service currentUser;
	@service flashMessages;
	@service intl;
	@service store;
	@service conversation;
	@service marketplaceAdapter;

	@tracked showForwardEditor;
	@tracked toggleConfirmDeleteNote;
	@tracked forwardModel;
	@tracked savedForwardCc = A([]);
	@tracked savedForwardBcc = A([]);
	@tracked toggleConfirmSplitTicket;
	
	convContainerClass = CONV_CONTAINER_CLASS;

	get convoActionsList() {
		return this.conversation.getConvoActionsList(this.args.conversation, this.args.ticketModel);
	}
	
	get hideAttachments() {
		return ! this.marketplaceAdapter.interfaceFormProperties.ticket["attachments-hidden"];
	}

	get translatedLanguage() {
		const language = LANGUAGES.find(lang => lang.code === this.args.conversation.translatedLang);
		return language?.name;
	}

	@action
	modifyStyles() {
		openLinksInNewTab(this.convContainerClass);
		removeInlineStyle(this.convContainerClass);
	}

	@action
	cancelAction() {
		this.showForwardEditor = false;
		this.forwardModel.unloadRecord();
	}

	@action
	convoCreateSuccessCallback({ type, responseData, isUserAtMentioned }) {
		this.cancelAction();
		this.flashMessages.success(this.intl.t(`fs.tickets.conversations.${type}_success_msg`));
		if(responseData.ticket) {
			delete responseData.ticket;
		}
		this.store.pushPayload({'conversation': responseData});
		if (type === "forward") {
			let recentConversation = this.store.peekRecord('conversation', responseData.id);
			this.args.onConversationCreate(recentConversation);
			this.args?.openGrantShareAccessModal({ recentConversation, isUserAtMentioned });

			// to show cc and bcc emails in the next reply editor
			this.savedForwardCc = recentConversation.ccEmails;
			this.savedForwardBcc = recentConversation.bccEmails;
		}
	}

	@action
	splitNote() {
		this.toggleConfirmSplitTicket = true;
	}

	@action
	forwardNote() {
		this.showForwardEditor = true;
		this.forwardModel = this.store.createRecord('conversation', {});
		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap['ticket']['showForwardEditor'], data: {} });
	}

	@action
	deleteNote() {
		this.toggleConfirmDeleteNote = true;
	}

	@action
	async deleteNoteConfirmation() {
		await this.conversation.deleteConversation(this.args.conversation, this.args.onConversationDelete, this.args.onConversationCreate);
		this.toggleConfirmDeleteNote = false;
	}

	@action
	async splitTicketConfirmation() {
		await this.conversation.splitConversation(this.args.conversation, this.args.ticketModel, this.args.onConversationDelete);
		this.toggleConfirmSplitTicket = false;
	}
}

import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { openLinksInNewTab,removeInlineStyle } from 'freshservice/utils/common';
import { CONV_CONTAINER_CLASS } from 'freshservice/constants/tickets/conversation';

export default class ModuleTicketsDetailsConversationCardsForwardComponent extends Component {
	
	@service currentUser;
	@service flashMessages;
	@service intl;
	@service store;
	@service conversation;
	@service marketplaceAdapter;

	@tracked toggleConfirmDeleteNote;
	@tracked replyModel;
	@tracked showReplyEditor;
	@tracked savedReplyCc = A([]);
	@tracked savedReplyBcc = A([]);
	@tracked forwardModel;
	@tracked showForwardEditor;
	@tracked savedForwardCc = A([]);
	@tracked savedForwardBcc = A([]);

	convContainerClass = CONV_CONTAINER_CLASS;

	get convoActionsList() {
		return this.conversation.getConvoActionsList(this.args.conversation, this.args.ticketModel);
	}
	
	get hideAttachments() {
		return ! this.marketplaceAdapter.interfaceFormProperties.ticket["attachments-hidden"];
	}

	get hasReplyPermission() {
		return this.conversation.replyTicketPermission(this.args.ticketModel);
	}

	get hasForwardPermission() {
		return this.conversation.forwardTicketPermission(this.args.ticketModel);
	}

	@action
	modifyStyles() {
		openLinksInNewTab(this.convContainerClass);
		removeInlineStyle(this.convContainerClass);
	}
	
	@action
	deleteNote() {
		this.toggleConfirmDeleteNote = true;
	}

	@action
	replyNote() {
		this.showForwardEditor = false;
		this.showReplyEditor = true;
		this.replyModel = this.store.createRecord('conversation', {});
		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap['ticket']['showReplyEditor'], data: {} });
	}

	@action
	forwardNote() {
		this.showReplyEditor = false;
		this.showForwardEditor = true;
		this.forwardModel = this.store.createRecord('conversation', {});
		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap['ticket']['showForwardEditor'], data: {} });
	}

	@action
	cancelAction(actionType) {
		this.showReplyEditor = false;
		this.showForwardEditor = false;
		if(actionType === "reply") {
			this.replyModel.unloadRecord();
		} else if (actionType === "forward") {
			this.forwardModel.unloadRecord();
		}
	}

	@action
	async deleteNoteConfirmation() {
		await this.conversation.deleteConversation(this.args.conversation, this.args.onConversationDelete, this.args.onConversationCreate);
		this.toggleConfirmDeleteNote = false;
	}

	@action
	async convoCreateSuccessCallback({ type, responseData, statusId, isUserAtMentioned }) {
		this.cancelAction(type);
		this.flashMessages.success(this.intl.t(`fs.tickets.conversations.${type}_success_msg`));

		if (type === "reply" && statusId) {
			await this.args.updateTicketPropertiesOnSendAndSet?.(responseData);
		}
		if(responseData.ticket) {
			delete responseData.ticket;
		}
		this.store.pushPayload({'conversation': responseData});
	
		if (type === "forward" || type === "reply") {
			let recentConversation = this.store.peekRecord('conversation', responseData.id);
			this.args.onConversationCreate(recentConversation);
			this.args?.openGrantShareAccessModal({ recentConversation, statusId, isUserAtMentioned });
			// to show cc and bcc emails in the next reply/forward editor
			if (type === "reply") {
				this.savedReplyCc = recentConversation.ccEmails;
				this.savedReplyBcc = recentConversation.bccEmails;

				// Transition to Tickets List view.
				statusId && this.conversation.navigateToList(statusId);
			} 
			else if (type === "forward") {
				this.savedForwardCc = recentConversation.ccEmails;
				this.savedForwardBcc = recentConversation.bccEmails;
			}
		}
	}
}

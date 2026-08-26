import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { openLinksInNewTab, removeInlineStyle } from 'freshservice/utils/common';
import { CONV_CONTAINER_CLASS } from 'freshservice/constants/tickets/conversation';
import { CONTEXTUAL_COLLAB_NOTE_SOURCE_ID } from 'freshservice/constants/tickets/conversation';
export default class ModuleTicketsDetailsConversationCardsNoteComponent extends Component {

	@service currentUser;
	@service flashMessages;
	@service intl;
	@service store;
	@service conversation;
	@service marketplaceAdapter;

	@tracked showNoteEditor;
	@tracked showForwardEditor;
	@tracked showReplyEditor;
	@tracked toggleConfirmDeleteNote;
	@tracked toggleConfirmSplitTicket;
	@tracked forwardModel;
	@tracked savedForwardCc = A([]);
	@tracked savedForwardBcc = A([]);
	@tracked replyModel;
	@tracked savedReplyCc = A([]);
	@tracked savedReplyBcc = A([]);
	@tracked isPrivateNote = this.args.conversation.private;

	convContainerClass = CONV_CONTAINER_CLASS;

	get hideAttachments() {
		return ! this.marketplaceAdapter.interfaceFormProperties.ticket["attachments-hidden"];
	}

	get convoActionsList() {
		return this.conversation.getConvoActionsList(this.args.conversation, this.args.ticketModel);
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
	cancelAction(actionType) {
		this.showNoteEditor = false;
		this.showForwardEditor = false;
		this.showReplyEditor = false;
		if (actionType === "forward") {
			this.forwardModel.unloadRecord();
		}
		else if(actionType === "note") {
			this.args.conversation.rollbackAttributes();
		}
		else if(actionType === "reply") {
			this.replyModel.unloadRecord();
		}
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
		if(type === "note") {
			this.args.updateAttachmentListState?.(responseData.attachments?.length);
		}

	}

	@action
	replyNote() {
		this.showNoteEditor = false;
		this.showForwardEditor = false;
		this.showReplyEditor = true;
		this.replyModel = this.store.createRecord('conversation', {});
		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap['ticket']['showReplyEditor'], data: {} });
	}

	@action
	forwardNote() {
		this.showNoteEditor = false;
		this.showReplyEditor = false;
		this.showForwardEditor = true;
		this.forwardModel = this.store.createRecord('conversation', {});
		this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap['ticket']['showForwardEditor'], data: {} });
	}

	@action
	splitNote() {
		this.toggleConfirmSplitTicket = true;
	}

	@action
	editNote() {
		this.showForwardEditor = false;
		this.showReplyEditor = false;
		this.showNoteEditor = true;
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

	@action
	hideViewMore() {
		if (this.args.conversation.source === CONTEXTUAL_COLLAB_NOTE_SOURCE_ID) {
			return false;
		} else {
			return this.args.sourceLocation === "ticketDetailsConversationList";
		}
	}
}

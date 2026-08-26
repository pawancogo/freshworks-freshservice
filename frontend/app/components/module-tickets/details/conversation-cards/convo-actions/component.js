import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

const MAX_VISIBLE_BTN_LENGTH = 2;

export default class ConversationCardsConvoActionsComponent extends Component {
    @service conversation;

    convoActionsList = this.args.convoActionsList;

    get showInsertReplyBtn() {
        // ref - from_email method in ticket.rb
		return this.conversation.replyTicketPermission(this.args.ticketModel) && this.args.parentTicketModal?.fromEmail;
	}

    get conversationActionsList() {
        let updatedConvoActionList = this.convoActionsList;
        if(this.conversation.mkpHideConvoEditBtnData !== undefined) {
            updatedConvoActionList = this.modifyConvoActionListFromMkp(updatedConvoActionList, this.conversation.mkpHideConvoEditBtnData, 'editNote');
        }
        if(this.conversation.mkpHideConvoDeleteBtnData !== undefined) {
            updatedConvoActionList = this.modifyConvoActionListFromMkp(updatedConvoActionList, this.conversation.mkpHideConvoDeleteBtnData, 'deleteNote');
        }

        return updatedConvoActionList;
    }

    modifyConvoActionListFromMkp(convoActionList, hideActionData, actionName) {
        if(convoActionList.some(a => a.actionName === actionName) && hideActionData == true) {
            return convoActionList.filter(action => action.actionName != actionName);
        } 
        return convoActionList;
    }

    get conversationActionsLength() {
        return this.conversationActionsList?.length;
    }

    get visibleBtns() {
        if (this.conversationActionsLength > MAX_VISIBLE_BTN_LENGTH) {
            return this.conversationActionsList?.slice(0, MAX_VISIBLE_BTN_LENGTH);
        }
        return this.conversationActionsList;
    }

    get moreBtns() {
        if (this.conversationActionsLength > MAX_VISIBLE_BTN_LENGTH) {
            return this.conversationActionsList?.slice(MAX_VISIBLE_BTN_LENGTH);
        }
        return [];
    }

    @action
    convoAction(btn) {
        this[btn.actionName]?.();
    }

    @action
    forwardNote() {
        this.args.forwardNote?.();
    }

    @action
    splitNote() {
        this.args.splitNote?.();
    }

    @action
	editNote() {
		this.args.editNote?.();
	}

    @action
    deleteNote() {
        this.args.deleteNote?.();
    }

    @action
    replyNote() {
        this.args.replyNote?.();
    }
}

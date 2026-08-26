import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
export default class ModuleTicketsDetailsConversationActionsChangeActionsComponent extends Component {
    @service conversation;

    get hasReplyPermission() {
        return (this.conversation.replyTicketPermission(this.args.ticketModel) && this.args.ticketModel.fromEmail);
    }

    get hasForwardPermission() {
        return this.conversation.forwardTicketPermission(this.args.ticketModel);
    }
}

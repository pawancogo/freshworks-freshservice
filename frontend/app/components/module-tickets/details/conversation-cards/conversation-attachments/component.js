import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class ModuleTicketsDetailsConversationCardsConversationAttachmentsComponent extends Component {
	@service currentUser;

	@tracked attachments = this.args.attachments.toArray();
	@tracked cloudFiles = this.args.cloudFiles.toArray();

	canDeleteAttachment = (this.args.allowDelete ?? true) && !this.args.ticketModel.archived && (this.currentUser.hasScopedAbilities(['edit_note'], this.args.ticketModel) || (this.currentUser.hasScopedAbilities(['edit_note_own'], this.args.ticketModel) && (this.args.authorId == this.currentUser.userId)));

	get attachmentsCount() {
		return this.attachments.length + this.cloudFiles.length;
	}

	@action
	deleteAttachment(targetFile) {
		this.attachments.removeObject(targetFile);
		this.args.onAttachmentDelete(this.args.convoId, 'attachments', targetFile);
	}

	@action 
	deleteCloudFile(targetFile){
		this.cloudFiles.removeObject(targetFile);
		this.args.onAttachmentDelete(this.args.convoId, 'cloudFiles', targetFile);
	}
}
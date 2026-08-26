import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class ModuleTicketsDetailsConversationCardsConversationAttachmentsComponent extends Component {
	@service currentUser;

	@tracked attachments = this.args.attachments.toArray();
	@tracked cloudFiles = this.args.cloudFiles ? this.args.cloudFiles.toArray() : [];

	get attachmentsCount() {
		return this.attachments.length + this.cloudFiles.length;
	}

	get isRTL() {
		const dir = document.documentElement.getAttribute('dir');
		return dir === 'rtl';
	}

	@action
	deleteAttachment(type, targetFile) {
		this.attachments.removeObject(targetFile);
		this.args.onAttachmentDelete(this.args.entityId, type, targetFile);
	}

	@action
	updateAttachments() {
		this.attachments = this.args.attachments.toArray();
		this.cloudFiles = this.args.cloudFiles ? this.args.cloudFiles.toArray() : [];
	}
}

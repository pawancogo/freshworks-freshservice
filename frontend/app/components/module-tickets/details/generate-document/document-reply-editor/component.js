import Component from '@glimmer/component';
import { EDITOR_FIELD_SELECTOR } from 'freshservice/constants/tickets/conversation';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class DocumentReplyEditor extends Component {
	@service intl;
	@service conversation;

	@tracked showCc = this.args.showCc;
	@tracked showBcc = this.args.showBcc;
	@tracked selectedFromOption = this.args.selectedFromOption;

	replyEditorElementId = '#document-reply-editor';

	get froalaFieldOptions() {
		return this.conversation.froalaFieldOptions(
			this.args.replyModel,
			this.args.ticketModel.id,
			'reply',
			this.replyEditorElementId,
			this.saveDraftAction,
			this.fromConversationCard,
			this.onFroalaEditorFocus
		);
	}

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	@action
	onFromChange() {
		// Since this field is always in disabled state, we are keeping this empty
	}

	@action
	onCcChange(ccEmails) {
		this.args.replyModel.ccEmails = ccEmails;
	}

	@action
	onBccChange(bccEmails) {
		this.args.replyModel.bccEmails = bccEmails;
	}

	@action
	clearCc() {
		this.showCc = false;
		this.args.replyModel.ccEmails = [];
	}

	@action
	clearBcc() {
		this.showBcc = false;
		this.args.replyModel.bccEmails = [];
	}

	@action
	toggleCc() {
		this.showCc = !this.showCc;
		let fieldSelector =
			'.reply-editor-head ' +
			this.intl.formatMessage(EDITOR_FIELD_SELECTOR, {
				fieldType: 'cc',
				editorType: 'reply',
			});
		this.conversation.focusField(fieldSelector, this.replyEditorElementId);
	}

	@action
	toggleBcc() {
		this.showBcc = !this.showBcc;
		let fieldSelector =
			'.reply-editor-head ' +
			this.intl.formatMessage(EDITOR_FIELD_SELECTOR, {
				fieldType: 'bcc',
				editorType: 'reply',
			});
		this.conversation.focusField(fieldSelector, this.replyEditorElementId);
	}
}

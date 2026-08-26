import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { openLinksInNewTab, removeInlineStyle } from 'freshservice/utils/common';
import { CONV_CONTAINER_CLASS } from 'freshservice/constants/tickets/conversation';
import moment from 'moment';
import { handleException } from 'freshservice/utils/roles-utils';

export default class ModuleTicketsDetailsConversationCardsDocumentComponent extends Component {

	@service conversation;
	@service dateTimeFormats;
	@service currentAccount;
	@service currentUser;
	@service intl;
	@service fetch;
	@service flashMessages;
	@service pubsub;

	@tracked attachments = this.args.conversation.attachments;

	convContainerClass = CONV_CONTAINER_CLASS;
	tooltipDelay = 100;

	get isDocListViewEnabled() {
		return this.currentAccount.hasTempFeature('esm_doc_list_view');
	}

	get requestedDocument() {
		return this.args.conversation.requestedDocument;
	}

	get generatedAttachment () {
		return this.isDocListViewEnabled ? this.requestedDocument?.attachment : this.attachments?.firstObject || {};
	}

	get lastModifiedAt () {
		return this.generatedAttachment?.lastModifiedAt ? moment(this.generatedAttachment.lastModifiedAt).format(this.dateFormat) : null;
	}

	get dateFormat() {
		return this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
	}

	get attachmentUrl() {
		return this.generatedAttachment?.attachmentUrl || "";
	}

	get truncatedAttachmentName() {
		const filename = this.generatedAttachment?.name || '';
		// Find the last occurrence of "_V" which indicates the version
		const versionIndex = filename.lastIndexOf("_V");
		return versionIndex >=0 ? filename.slice(0, versionIndex + 1) : filename;
	}

	get attachmentVersionAndExtension() {
		const filename = this.generatedAttachment?.name;
		// Find the last occurrence of "_V" which indicates the version
		const versionIndex = filename.lastIndexOf("_V");
		return versionIndex >=0 ? filename.slice(versionIndex + 1) : '';
	}

	get canDeleteRequestedDocument() {
		// We should not show delete icon in attachment preview modal using this.args.allowDelete we are hiding it.
		const canShowDeleteBtn = this.isDocListViewEnabled && (this.args.allowDelete ?? true);
		const permission = this.generatedAttachment?.isRestricted ? 'delete_requested_document_restricted' : 'delete_requested_document';
		return canShowDeleteBtn && this.currentUser.hasScopedAbilities([permission], this.args.ticketModel);
	}

	@action
	modifyStyles() {
		openLinksInNewTab(this.convContainerClass);
		removeInlineStyle(this.convContainerClass);
	}

	@action
	onClickAttachment() {
		if(this.args.onClickAttachment && this.generatedAttachment.active) {
			this.args.onClickAttachment(this.generatedAttachment);
		}
	}

	@task(function*() {
		// api call to delete the requested document
		try {
			yield this.fetch.request(`requested_documents/${this.requestedDocument.id}`, {
				method: 'DELETE'
			});
			this.args.afterAttachmentDeleted();
			this.pubsub.trigger('ticketDetails-refreshConversations--pubsubEvent');
			this.flashMessages.success(this.intl.t('fs.form.attachfile.delete_success_message'));
		} catch (error) {
			handleException({
				errors: error?.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		}
	}) deleteAttachmentTask;
}

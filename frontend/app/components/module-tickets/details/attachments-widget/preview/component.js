import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import TimeUtil from 'freshservice/utils/time-util';
import { handleException } from 'freshservice/utils/roles-utils';
import { TABLE_SHORTCUTS } from 'freshservice/constants/keyboard-shortcut-trap';
import { ATTACHABLE_TYPES, ATTACHMENT_LIST_CONTEXT_NAME } from 'freshservice/constants/tickets/attachments-widget';
import { waitForElementAndAct } from "freshservice/utils/common";

export default class ModuleTicketsAttachmentsWidgetPreviewComponent extends Component {
	@service intl;
	@service flashMessages;
	@service fetch;
	@service store;
	@service moment;
	@service dateTimeFormats;

	@reads('args.ticketModel') ticketModel;
	@reads('args.previewOnly') previewOnly;

	@tracked hideSidePanel = false;
	@tracked attachment = {};
	@tracked context = null;
	@tracked pagination = {};
	@tracked previousAttachmentId = null;
	@tracked nextAttachmentId = null;
	@tracked parentId = null;
	keyboardShortcut = {
		left: TABLE_SHORTCUTS.ARROW_LEFT,
		right: TABLE_SHORTCUTS.ARROW_RIGHT
	};
	attachableTypes = ATTACHABLE_TYPES;
	ticketAndRequestedItemAttachableTypes = [ATTACHABLE_TYPES.ticket, ...ATTACHABLE_TYPES.requestedItem];

	get attachmentInfo() {
		return this.intl.t('fs.tickets.attachments.preview.attached_info', {
			attached_on: TimeUtil.formatDate(this.attachment.createdAt, this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormatted'], this.moment),
			attached_by: this.attachment.uploadedBy
		});
	}
	
	get paginationInfo() {
		return this.intl.t('fs.common.prev_next_text', { current: this.pagination?.page || 1, total: this.pagination?.count || 1 });
	}

	get downloadUrl() {
		return `${this.attachment.canonicalPath}?download=true`;
	}
	get contextTitle() {
		if(this.isDescriptionAttachment) {
			return this.intl.t('fs.common.description');
		} else if(this.isRequestedItemAttachment) {
			return this.intl.t('fs.common.requested_item');
		} else {
		   return this.intl.t('fs.tickets.conversations.title');
		}
	}

	get isDescriptionAttachment() {
		return !!this.attachment.attachableType && this.attachment.attachableType === this.attachableTypes.ticket;
	}

	get isRequestedItemAttachment() {
		return !!this.attachment.attachableType && this.attachableTypes.requestedItem.includes(this.attachment.attachableType);
	}
	
	get isConversationAttachment() {
		return !!this.attachment.attachableType && !this.ticketAndRequestedItemAttachableTypes.includes(this.attachment.attachableType);
	}

	get isAttachmentListContext() {
		return this.context?.name === ATTACHMENT_LIST_CONTEXT_NAME;
	}

	get contextAttachments() {
		return this.context?.attachments.toArray() || [];
	}

	get hasNoAccess() {
		return !this.attachment?.hasAccess;
	}

	constructor() {
		super(...arguments);
		this.context = this.args.context;
		if (this.isAttachmentListContext) {
			this.fetchPreviewAttachment.perform(this.args.attachment.id);
		} else {
			this.updatePreviewDetails(this.args.attachment);
		}
	}

	updatePreviewDetails(attachment) {
		this.setAttachment(attachment);
		this.setPaginationInfo(attachment);
	}

	setAttachment(attachment) {
		this.attachment = { id: attachment.id, ...attachment.toJSON() };
		if (this.parentId !== attachment.parentId) {
			this.parentId = attachment.parentId;
		}
		if (!this.previewOnly) {
			this.scrollToSelectedAttachment();
		}
	}

	setPaginationInfo(attachment) {
		// Check if the attachment contains metadata (from API response)
		if (attachment.meta) {
			// Set pagination details from the API response
			this.pagination = { page: attachment.meta.page, count: attachment.meta.count };
			// Set the IDs for the previous and next attachments based on the API response
			this.previousAttachmentId = attachment.meta.previous_attachment_id;
			this.nextAttachmentId = attachment.meta.next_attachment_id;
		} else { 
			// If metadata is not available, calculate pagination details from client-side data
			// Find the current page by locating the index of the attachment in the contextAttachments array
			const page = (this.contextAttachments.findIndex(({ id }) => attachment?.id === id) || 0) + 1;
			// Set pagination details using the calculated page and the total number of attachments
			this.pagination = { page, count: this.contextAttachments.length || 0 };
			// Set the IDs for the previous and next attachments based on the contextAttachments array
			this.previousAttachmentId = this.contextAttachments[page - 2]?.id;
			this.nextAttachmentId = this.contextAttachments[page]?.id;
		}
	}

	@(task(function* (attachmentId) {
		try {
			const params = {
				attachable_type: this.args.attachableType,
				requested_item_ids: this.args.attachmentSRIds,
				ticket_id: this.ticketModel.id,
				include: 'adjacent_attachments'
			};
			const queryString = new URLSearchParams(
				Object.entries(params).reduce((acc, [key, value]) => {
					if (!Array.isArray(value)) {
						return acc.concat([[key, value]]);
					}
					return value.length > 0 ? acc.concat(value.map(v => [`${key}[]`, v])) : acc;
				}, [])
			).toString();
			// Eg: https://example.com/api/attachments?attachable_type=ticket&requested_item_ids[]=101&requested_item_ids[]=102&ticket_id=555&include=adjacent_attachments
			const url = `attachments/${attachmentId}/preview?${queryString}`;
			const previewAttachment = yield this.fetch.request(url);
			let attachment = this.store.peekRecord('attachment', attachmentId);
			if (!attachment) {
				yield this.store.pushPayload({ 'attachment': previewAttachment.attachment });
				attachment = this.store.peekRecord('attachment', attachmentId);
			}
			this.setAttachment(attachment);
			this.setPaginationInfo(previewAttachment);
		} catch (e) {
			handleException({
				errors: e?.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		}
	}).drop()) fetchPreviewAttachment;

	@action
	toggleSidePanel() {
		this.hideSidePanel = !this.hideSidePanel;
	}

	@action
	showPreviousAttachment() {
		if (!this.previousAttachmentId) return; // Prevent further action when navigating with keyboard shortcuts when there's no previous attachment
		if(this.isAttachmentListContext) {
			this.previousAttachmentId && this.fetchPreviewAttachment.perform(this.previousAttachmentId);
		} else {
			this.updatePreviewDetails(this.contextAttachments[this.pagination.page - 2]);
		}
	}

	@action
	showNextAttachment() {
		if (!this.nextAttachmentId) return; // Prevent further action when navigating with keyboard shortcuts when there's no next attachment
		if(this.isAttachmentListContext) {
			this.nextAttachmentId && this.fetchPreviewAttachment.perform(this.nextAttachmentId);
		} else {
			this.updatePreviewDetails(this.contextAttachments[this.pagination.page]);
		}
	}

	@action
	onClickAttachment(context, attachment) {
		if (attachment.id === this.attachment.id) return;
		if (this.isAttachmentListContext) {
			this.fetchPreviewAttachment.perform(attachment.id);
		} else {
			this.context = context;
			/*
				Refresh the conversation only when the user clicks on an attachment from a different conversation than the currently active one.
				This applies only in the case of conversations and is done to bring the newly selected conversation to the top.
			*/
			this.updatePreviewDetails(attachment);
		}
	}

	@action
	scrollToSelectedAttachment() {
		waitForElementAndAct('.context-content', '.list-file-item.selected, .generated-doc.selected', (targetElement) => {
			targetElement.scrollIntoView({ block: 'nearest' });
		});
	}
}

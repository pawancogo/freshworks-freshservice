import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { all } from 'rsvp';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';

import {
	getTableConfig,
	TABLE_MODULE_CONFIG,
	ATTACHABLE_TYPES,
	ATTACHMENT_LIST_CONTEXT_NAME,
	SR_LIMITS
} from 'freshservice/constants/tickets/attachments-widget';
import { COLUMN_CUSTOMIZER } from 'freshservice/constants/module-view';
import { handleException } from 'freshservice/utils/roles-utils';
import { chunkArray } from 'freshservice/utils/common';

export default class ModuleTicketsAttachmentsWidgetComponent extends Component {

	@service intl;
	@service store;
	@service fetch;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service attachmentsWidget;
	@service marketplaceAdapter;

	@reads('args.ticketModel') ticketModel;
	@reads('args.canShowMkpTicketAttachment') canShowMkpTicketAttachment;

	@tracked isTableDataLoaded = false;
	@tracked canShowAttachmentsListModal = false;
	@tracked rows;
	@tracked meta;
	@tracked showAttachmentPreview = false;
	@tracked attachment = null;
	@tracked context = null;
	@tracked attachmentSRIds = [];
	@tracked modalTriggerId;
	@tracked attachmentListExpanded = true;
	@tracked refreshAttachmentsOnShow;

	columns = getTableConfig(this.intl);
	moduleConfig = TABLE_MODULE_CONFIG;
	page = 1;
	canShowTicketAndConvAttachment = this.canShowMkpTicketAttachment;
	isInitialApiHitToGetSRIds = false;
	elementToFocusOnBack = null;

	get perPage() {
		return this.currentUser.perPageCount || this.moduleConfig.perPage;
	}

	get hasAttachments() {
		return this.meta?.count > 0;
	}

	get recentThreeAttachments() {
		return this.rows.length > 3 ? this.rows.slice(0, 3) : this.rows;
	}

	get showTicketAttachment() {
		return !this.ticketModel.brFieldStates?.attachment_ids?.hidden;
	}

	get hasMoreRequestedItems() {
		return this.ticketModel.requestedItems.length > SR_LIMITS.MAX_SERVICE_ITEM;
	}

	get showAttachmentList() {
		return this.attachmentListExpanded && !this.hasMoreRequestedItems;
	}

	get isDocListViewEnabled() {
		return this.currentAccount.hasTempFeature('esm_doc_list_view');
	}

	get isHideSRAttachmentEnabled() {
		return this.currentAccount.hasTempFeature('app_sr_hide_attachments');
	}

	get hideSRAttachmentsViaMkp() {
		return this.isHideSRAttachmentEnabled && !this.canShowMkpTicketAttachment;
	}

	get showAllSRAttachmentsViaMkp() {
		return this.isHideSRAttachmentEnabled && this.canShowMkpTicketAttachment;
	}

	// Returns the list of attachable types based on MKP and ticket business rules attachment visibility.
	// This list is used by the API to filter and display relevant attachments in the attachment list.
	get attachableType() {
		const attachableType = [];
		// If MKP app allows attachments to show, include 'conversation' and conditionally 'ticket' based on its attachment business rule.
		if(this.canShowTicketAndConvAttachment) {
			attachableType.push(ATTACHABLE_TYPES.conversation);
			// If ticket business rules permit showing attachments, include 'ticket' attachable type.
			if(this.showTicketAttachment) {
				attachableType.push(ATTACHABLE_TYPES.ticket);
			}
			if (this.isDocListViewEnabled) {
				attachableType.push(ATTACHABLE_TYPES.requestedDocument);
			}
		}
		return attachableType;
	}

	constructor() {
		super(...arguments);
		this.setTableViewPreferences();
		this.refreshAttachmentList();
	}

	@(task(function*() {
		const requestedItemIds = this.ticketModel.requestedItems.mapBy('id');
		const requestedItemIdsInBatches = chunkArray(requestedItemIds, SR_LIMITS.BR_VALIDATION_BATCH_SIZE);

		const results = yield all(
			requestedItemIdsInBatches.map(chunkIds => {
				const queryParam = chunkIds.map(id => `requested_item_ids[]=${id}`).join('&');
				const url = `tickets/${this.ticketModel.id}/eval-sr-rule?${queryParam}`;
				return this.fetch.request(url, { method: 'GET' });
			})
		);
	  
		return results.flatMap(res => res?.requested_item_ids || []);
	})) fetchAttachmentVisibleSRIds;

	@(task(function*(shouldFetchSRIDs) {
		// When feature is enabled and MKP hides attachments, dont show requested items attachments too
		if(this.hideSRAttachmentsViaMkp) {
			return [];
		}
		
		// Check if ticket has Attachment related Business rules, if yes then show/hide SR item attachments based on ticket BR
		// showing attachment via BR should also consider the MKP setting for showing/hiding attachments
		if(this.ticketModel.bROnShowORHideAttachment || this.showAllSRAttachmentsViaMkp) {
			return this.showTicketAttachment ? this.ticketModel.requestedItems.mapBy('id') : [];
		}
		if(!shouldFetchSRIDs) {
			return this.attachmentSRIds;
		}
		// If the ticket has no business rules, fetch the SR IDs for which attachments should be shown after BR evaluation on the backend.
		// This API is called initially and also when an SR item with attachments is added, updated, or deleted.
		// API processes requests in batches of 5 to reduce load on a single server and returns a consolidated list of visible SR IDs.
		try {
			const attachmentVisibleSRIds = yield this.fetchAttachmentVisibleSRIds.perform();
			this.afterEvalSRRuleApiSuccess();
			return attachmentVisibleSRIds;
		} catch(e) {
			handleException({
				errors: e?.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
			return [];
		}
	}).restartable()) getSRIdsAfterBR;

	afterEvalSRRuleApiSuccess() {
		/*
			We need to set `this.isInitialApiHitToGetSRIds` to true after the API call completes successfully,
			because if a previous task was cancelled before finishing the request,
			the new task will detect that the initial API call didn’t complete (via the `shouldFetchSRIDs` flag)
			and will proceed to make the request and return the response.
		*/
		this.isInitialApiHitToGetSRIds = true;
	}

	@(task(function*() {
		this.isTableDataLoaded = false;
		const shouldFetchSRIDs = !this.isInitialApiHitToGetSRIds || this.args.attachmentListState.refreshSRBR;
		this.attachmentSRIds = yield this.getSRIdsAfterBR.perform(shouldFetchSRIDs);
		yield this.attachmentsWidget.getAttachmentsList.perform({
			attachmentsPayload: {
				ticketId : this.ticketModel.id,
				page: this.page,
				per_page: this.perPage,
				attachable_type: this.attachableType,
				requested_item_ids: this.attachmentSRIds
			}
		}).then((attachments) => {
			this.rows = attachments.toArray();
			this.meta = attachments.meta;
		}).catch(e => {
			handleException({
				errors: e?.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		}).finally(() => {
			this.isTableDataLoaded = true;
			this.refreshAttachmentsOnShow = false;
		})
	}).restartable()) getAttachmentsList;

	// On MKP app event, check if the attachment state was changed and then refresh the attachment list
	@action
	handleMkpTicketAttachmentStateChange() {
		const isStateChanged = this.canShowTicketAndConvAttachment !== this.canShowMkpTicketAttachment;
		this.canShowTicketAndConvAttachment = this.canShowMkpTicketAttachment;
		if(isStateChanged) {
			this.handleAttachmentListRefresh();
		}
	}

	@action
	refreshAttachmentList() {
		if(this.args.attachmentListState?.refresh) {
			this.handleAttachmentListRefresh();
		}
	}

	// If the attachment list is shown, refresh the list.
	// If the list is not shown, set a flag to refresh it when the list is shown when expand button or 'here' button is clicked.
	handleAttachmentListRefresh() {
		if(this.showAttachmentList) {
			this.getAttachmentsList.perform();
		} else {
			this.refreshAttachmentsOnShow = true;
		}
	}

	setTableViewPreferences() {
		this.currentUser.setPreferredTableView(this.moduleConfig.module, COLUMN_CUSTOMIZER.TABLE_VIEW_TYPES.compact);
	}

	@action
	setAttachmentPreview(attachment, context) {
		if (attachment) {
			this.attachment = attachment;
			this.context = context;
			this.showAttachmentPreview = true;
		}
	}

	@action
	onAttachmentChange() {
		if (this.args.attachment && this.args.context) {
			this.setAttachmentPreview(this.args.attachment, this.args.context);
			this.modalTriggerId = `#attachment-${this.args.attachment.id}`;
		}
	}

	@action
	onClickViewAll(e) {
		this.modalTriggerId = `#attachments-widget-section #${e.target.id}`;
		this.canShowAttachmentsListModal = true;
	}

	@action
	onClickHereBtn(e) {
		if(e.target.id === 'att-list-modal-tigger-btn') {
			if(this.refreshAttachmentsOnShow) {
				this.getAttachmentsList.perform();
			}
			this.onClickViewAll(e);
		}
	}

	@action
	toggleAttachmentList() {
		this.attachmentListExpanded = !this.attachmentListExpanded;
		if (this.showAttachmentList && this.attachmentListExpanded && this.refreshAttachmentsOnShow) {
			this.getAttachmentsList.perform();
		}
	}

	@action
	hideAttachmentsListModal() {
		this.canShowAttachmentsListModal = false;
		this.modalTriggerId = null;
		this.elementToFocusOnBack = null;

	}

	resetPreviewData() {
		this.showAttachmentPreview = false;
		this.attachment = null;
		this.context = null;
	}

	@action
	onClickBackFromPreview() {
		this.resetPreviewData();
		this.canShowAttachmentsListModal = true;
		if (this.elementToFocusOnBack) {
			this.elementToFocusOnBack.focus();
		}
	}
	
	@action onClosePreview() {
		this.resetPreviewData();
		this.hideAttachmentsListModal();
	}

	@action rowClickCallback(row, event) {
		if (event.target.classList.contains('file-name')) {
			if (!this.canShowAttachmentsListModal) {
				this.modalTriggerId = `#attachments-widget-section #${event.target.id}`;
			} else {
				this.elementToFocusOnBack = event.target;
			}
			this.setAttachmentPreview(row, { name: ATTACHMENT_LIST_CONTEXT_NAME, attachments: this.rows });
		}
	}

	// EmberTableWrapper requires this method
	@action
	shortcutsHandler() {}
}

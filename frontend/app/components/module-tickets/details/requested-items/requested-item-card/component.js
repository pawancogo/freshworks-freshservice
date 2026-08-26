import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { set, action, computed } from '@ember/object';
import { task, timeout } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { isPresent } from '@ember/utils';
import { reads, bool } from 'macro-decorators';
import { ITEM_TYPE_MAPPING_KEY_BY_VALUE, REQUESTED_ITEM_STAGE_KEY_BY_VALUE, LOANER_REQUESTED_ITEM_STAGE_KEY_BY_VALUE, SR_REQUESTED_ITEM_SHOW_URL, SR_CUSTOM_ATTACHMENT_FIELDS_URL, SR_REQUESTED_ITEM_STAGE_UPDATE_URL, CHECKLIST_STATUS } from 'freshservice/constants/service-requests/common';
import { CHECKLIST, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';
import {
	POLLING_INTERVAL,
	MAX_RETRIES,
	DEFAULT,
	PENDING,
	COMPLETED,
	FAILED,
	LIMIT_REACHED,
	ESIGN_EMAIL_VALIDATION_FAILED,
	REGENERATE_VALID_STATUSES,
	MKP_ESIGN_VALID_STATUSES,
	WARNING,
	ERROR,
	SUCCESS,
	SIGNATURE_STATUS_BADGE_MAPPING,
	SIGNATURE_STATUS_TRANSLATIONS_MAPPING,
	SIGNATURE_STATUS_INFO_TRANSLATIONS_MAPPING,
	SIGNATURE_INITIATION_FAILED
} from 'freshservice/constants/admin/document-templates/generate-document';

class BrRequestedItems {
	@tracked hidden = null;
	@tracked editable = true;
}

// TODO - Pugazh - Refactor this component to have a separate component for document generation

export default class ModuleTicketsDetailsRequestedItemsRequestedItemCardComponent extends Component {
	pollingTries = 0;
	isPollingInProgress = false;
	_pushedCustomAttachmentIds = new Set();

	@service currentAccount;
	@service currentUser;
	@service intl;
	@service fetch;
	@service flashMessages;
	@service store;
	@service pubsub;
	@service marketplaceAdapter;
	@service srForm;
	@service('sockets.requested-item-rts') _requestedItemRts;
	@service widgetsSidebar;
	@service checklistView;

	@bool('args.hideActions') hideActions;
	@reads('args.reqItem.esignProvider') esignProvider;

	@tracked reqItemMoreInfo = null;
	@tracked openFulfillRequestModal = false;
	@tracked openGenerateDocumentModal = false;

	@tracked toggleEditItemModal = false;
	@tracked isCardExpanded = this.args.isFirstItem;

	@tracked brRequestedItems = new BrRequestedItems();
	@tracked disableDocGenBtn = true;
	@tracked docGenViewMode = false;
	@tracked requestStatusInfo = null;
	@tracked brFulfillRequestState = this.args.serviceRequest.brFieldStates?.fulfill_request || {};
	@tracked showAttachments = true;
	@tracked reqItemModelInfo;
	@tracked showRegenConfirmModal;
	@tracked isRegenerateDocRequest;
	@tracked activeDocument;
	@tracked isSignRequestSuccess;
	@tracked openGenerateModalInViewMode = false;
	@tracked checklistFetchFailed = false;

	get checklistId() {
		return this.args.reqItem?.checklist_id ?? null;
	}

	accCurrencySymbol = this.currentAccount.currencySymbol;
	//TODO : The changes here will be fixed as part of fulfillment story for D42
	isReqItemPermanent = (this.args.reqItem.item.item_type.id == ITEM_TYPE_MAPPING_KEY_BY_VALUE['PERMANENT']) && (this.currentAccount.isD42Enabled ? true : isPresent(this.args.reqItem.item.ci_type?.id));
	isReqItemSoftware = this.args.reqItem.item.item_type.id == ITEM_TYPE_MAPPING_KEY_BY_VALUE['SOFTWARE'];
	isReqItemLoaner = this.args.reqItem.item.item_type.id == ITEM_TYPE_MAPPING_KEY_BY_VALUE['LOANER'];
	isReqItemDocument = this.args.reqItem.item.item_type.id == ITEM_TYPE_MAPPING_KEY_BY_VALUE['DOCUMENT'];
	CANCELLED_STAGE = this.isReqItemLoaner ? LOANER_REQUESTED_ITEM_STAGE_KEY_BY_VALUE['CANCELLED'] : REQUESTED_ITEM_STAGE_KEY_BY_VALUE['CANCELLED'];

	get isSignedDocRequest() {
		return this.isEsignDataLoaded && this.args.reqItem.esignDocument;
	}

	get isChildItemAttachmentEnabled() {
		return this.currentAccount.hasTempFeature('itsm_sr_item_attachment')
	}
	
	//eslint-disable-next-line
	@computed('args.serviceRequest.bROnShowORHideAttachment')
	get showAttachmentViaTicketBR() {
		return  this.args.serviceRequest.bROnShowORHideAttachment ? !this.args.serviceRequest.brFieldStates.attachment_ids.hidden : null;
	}

	get customAttachmentFeatureEnabled() {
		return this.currentAccount.isSupportV2 && this.currentAccount.hasTempFeature('itsm_sr_new_fields') && this.currentAccount.hasFeature('formula_attachment_fields');
	}
	get attachmentConfigCheck() {
		return !this.attachmentMandatory || (this.attachmentMandatory && (this.reqItemModelInfo.attachments.length + this.reqItemModelInfo.cloudFiles.length) > 1);
	}

	get attachmentMandatory() {
		return this.reqItemModelInfo?.item?.attachment_mandatory;
	}

	get canDeleteAttachment() {
		return this.args.allowDelete && this.attachmentConfigCheck;
	}

	get showAttachmentsViaMkp() {
		return !(this.currentAccount.hasTempFeature('app_sr_hide_attachments') && this.marketplaceAdapter.interfaceFormProperties.ticket["attachments-hidden"]);
	}

	get showAttachmentComponent() {
		return  this.isChildItemAttachmentEnabled && (this.showAttachmentViaTicketBR ?? this.showAttachments) && this.showAttachmentsViaMkp;
	}

	get toggleText(){
		return this.isCardExpanded ? this.args.hideInfoText : this.args.moreInfoText;
	}

	get isTicketArchived() {
		return this.args.serviceRequest.archived
	}

	get canFulfillDocSR() {
		let workspaceId = this.args.serviceRequest?.workspaceId;
		return !this.args.serviceRequest.isSharedWithoutModuleAccess && this.currentUser.hasAbility('reply_ticket', workspaceId) && this.currentUser.hasAbility('edit_ticket_properties', workspaceId);
	}

	get showGenerateDocumentOption(){
		return this.canFulfillDocSR && this.isReqItemDocument && !this.args.serviceRequest.isClosed && !this.args.serviceRequest.deleted;
	}

	get showFulFillBtn() {
		const showSoftware = !this.currentAccount.isD42Enabled || this.currentAccount.isSamEnabled;
		return this.args.canUserFulfillSR && (this.isReqItemPermanent || (this.isReqItemSoftware && showSoftware));
	}

	get isEditableAndActive() {
		return this.args.serviceRequest.isEditable && this.args.serviceRequest.isActive;
	}

	get showDeleteBtn() {
		return (
			!this.args.reqItem.isParent
			&& this.isEditableAndActive
			&& !this.args.serviceRequest.isUnderApprovalOrApproved
		);
	}

	get isItemHasAttachment() {
		return this.reqItemModelInfo?.attachments?.length || this.reqItemModelInfo?.cloudFiles?.length;
	}

	get canEditReqItem() {
		return (
			this.currentAccount.hasFeature('service_catalog')
			&& !this.brRequestedItems.hidden // Show edit button only if no BR is configured to hide
			&& this.args.serviceRequest.isEditable
			// BR configured to show "edit-items" can only override restrictions due to approval status
			&& (this.args.serviceRequest.isActiveSR || this.brEditRequestedItemsExecutable)
			&& !this.args.reqItem.item.deleted
			&& !this.isTicketArchived
		);
	}

	get brEditRequestedItemsExecutable() {
		// Execute show "edit-items" BR only on active tickets
		return this.args.serviceRequest.isActive && this.brRequestedItems.hidden === false;
	}

	get canUpdateStage() {
		return (
			!this.hideActions
			&& this.args.serviceRequest.isEditable
			&& !this.args.serviceRequest.isClosed
			&& !this.args.serviceRequest.deleted
			&& !this.args.serviceRequest.spam
		);
	}

	get isRequestedItemFulfilled() {
		return this.args.reqItem?.stage.id === REQUESTED_ITEM_STAGE_KEY_BY_VALUE.FULFILLED || this.toBeFulfilledAssetCount === 0
	}

	get disableFulFillBtn() {
		return this.isRequestedItemFulfilled || this.args.serviceRequest.isClosed || this.args.reqItem.documentFulfilled;
	}

	/** Loaner SR in Delivered — align with stage-dropdown “fulfilled” path for checklist widget sync. */
	get isLoanerDelivered() {
		return (
			this.isReqItemLoaner &&
			this.args.reqItem?.stage?.id === LOANER_REQUESTED_ITEM_STAGE_KEY_BY_VALUE['DELIVERED']
		);
	}

	/** Drives checklistView refresh + selective cache invalidation (fulfill disabled or loaner delivered). */
	get checklistWidgetSyncDisabled() {
		return this.disableFulFillBtn || this.isLoanerDelivered;
	}

	get toBeFulfilledAssetCount() {
		let toBeFulfilledCount = this.args.reqItem.quantity - this.args.reqItem.fulfilledQuantity;
		return (toBeFulfilledCount > 0 ? toBeFulfilledCount : 0);
	}

	get isReqItemCancelled() {
		return this.args.reqItem.stage.id == this.CANCELLED_STAGE;
	}

	get checklistStatus() {
		return this.args.reqItem?.checklist_status;
	}
	
	get isChecklistEnabled() {
		return this.currentAccount.hasTempFeature('esm_agent_checklist');
	}

	/** Status 1 = pending RTS evaluation — disable fulfilment actions until resolved. */
	get isChecklistPending() {
		return this.isChecklistEnabled && this.checklistStatus === CHECKLIST_STATUS.PENDING;
	}

	/** Disable stage/actions when checklist is pending or fetch failed. */
	get isChecklistBlocked() {
		return this.isChecklistPending || this.checklistFetchFailed;
	}

	get checklistBlockedTooltip() {
		if (this.checklistFetchFailed) return this.intl.t('fs.tickets.checklist.fetch_error_tooltip');
		if (this.isChecklistPending) return this.intl.t('fs.tickets.checklist.loading');
		return null;
	}

	/** Status 3 = matched, show checklist with slidedown. */
	get shouldShowChecklist() {
		return this.isChecklistEnabled && this.checklistStatus === CHECKLIST_STATUS.CHECKLIST_MATCHED && this.checklistId != null;
	}

	/** Checklist data from shared cache — reactive to service cache updates. */
	get checklistData() {
		this.checklistView.checklistCacheVersion;
		return this.checklistView.getChecklist(this.checklistId);
	}

	@action
	noop(event) {
		event?.preventDefault?.();
		// Prevents default on disabled checklist-pending buttons (keeps them focusable for tooltip)
	}

	@action
	setChecklistFetchFailed(failed) {
		this.checklistFetchFailed = failed;
	}

	get hasDocGenPrivilege() {
		if(this.currentAccount.hasOrIsOldSandboxAccount) {
			return true;
		}

		// As we refer the serviceRequest model, A user who has edit permission to the ticket, changes group/agent value, hasDocGenPrivilege is computed and generate button is enabled 
		// even before the ticket property is saved in DB. So, need to restrict this in backend as well.
		let restrictedDocPrivileges, normalDocPrivileges;

		if (this.currentAccount.hasTempFeature('esm_doc_list_view')) {
			restrictedDocPrivileges = ['generate_requested_document_restricted']
			normalDocPrivileges = ['generate_requested_document']
		} else {
			restrictedDocPrivileges = ['generate_view_restricted_docs']
			normalDocPrivileges = ['generate_view_docs']
		}

		const scopedAbilities = this.args.reqItem.isRestrictedDocument ? restrictedDocPrivileges : normalDocPrivileges;
		
		return this.currentUser.hasScopedAbilities(scopedAbilities, this.args.serviceRequest);		
	}

	get isEsignProviderDisabled() {
		return this.isNonNativeEsignProvider && this.esignProvider?.isDisabled;
	}

	get isGenerateDocumentDisabled() {
		const disableEsign = this.isNonNativeEsignProvider ? this.isEsignProviderDisabled : (!this.docGenViewMode && this.args.eSignatureLimitReached);
		const isDisabled = this.isSignedDocRequest && (this.disableDocGenBtn || disableEsign);
		return !this.hasDocGenPrivilege || isDisabled;
	}

	get showRegenerateDocOption() {
		const hasDocGenAccess = this.hasDocGenPrivilege && this.showGenerateDocumentOption;
		// non esign document regeneration - allowed only if the req item stage is fullfilled
		const canRegenDoc = this.args.reqItem.documentFulfilled && !this.isSignedDocRequest;
		// esign document regeneration - allowed only if the active document is in a valid state for regeneration
		const canRegenEsignDoc = this.isSignedDocRequest && !this.esignProvider?.isDisabled && (this.args.reqItem.documentFulfilled && this.activeDocument?.status === DEFAULT || REGENERATE_VALID_STATUSES.includes(this.activeDocument?.status));
		return hasDocGenAccess && (canRegenDoc || canRegenEsignDoc);
	}

	get canShowSignatureStatus() {
		return this.isSignedDocRequest && !this.args.serviceRequest.isClosed;
	}

	get isNonNativeEsignProvider() {
		return this.isSignedDocRequest && !!this.esignProvider && this.esignProvider?.id > 0;
	}

	get nonNativeEsignProviderDisableMsg() {
		if (!this.hasDocGenPrivilege) {
			return this.intl.t("fs.module_admin.document_templates.send_for_esign_no_access");
		}
		if (this.isEsignProviderDisabled) {
			return this.intl.t("fs.module_admin.document_templates.esign_provider_disabled", { app_name: this.esignProvider.name });
		}
		return null;
	}

	get showCreditsLimitReachedTooltip() {
		return this.isSignedDocRequest && this.args.eSignatureLimitReached && !this.isNonNativeEsignProvider;
	}

	get isEsignDataLoaded() {
		// Do respective action if esignAppId is defined (0 or greater), 
		// indicating loadEsignProviderSettings has completed and e-sign data is set.
		return this.args.reqItem.esignAppId >= 0;
	}

	constructor() {
		super(...arguments);
		this.fetchReqItemMoreInfo();
		this.applyBrStates();
	}

	@action
	onEsignAppIdChange() {
		if (this.canShowSignatureStatus) {
			this.fetchActiveDocument.perform();
		}
		if (this.isSignedDocRequest) {
			// We are subscribing to the active document of the requested item here.
			// This is not an RTS subscription — RTS subscribe happens on page load.
			this._requestedItemRts.subscribe(this.args.reqItem.id, this.rtsHandler.bind(this));
		}
	}

	rtsHandler(rtsActiveDocument) {
		if (rtsActiveDocument && (rtsActiveDocument.id !== this.activeDocument?.id || rtsActiveDocument?.status !== this.activeDocument?.status)) {
			this.handleActiveDocumentResponse(rtsActiveDocument);
			this.args.reqItem.reload();
		}
	}

	@action
	async onAssetFulfillCompletion(count) {
		this.closeFulfillRequestModal();
		// Reload ticket model to get updated associatedCisAndServicesIds
		if (this.args.serviceRequest && this.currentAccount.isD42Enabled) {
			await this.args.serviceRequest.reload();
			this.pubsub.trigger('ticketDetails-refreshInventoryAndServices--pubsubEvent');
		}
		this.args.loadRequestedItemsListFn();
		/* istanbul ignore next */
		this.args.updateTabCount(count, this.currentAccount.isD42Enabled ? 'inventory_and_services' : 'assets');
	}

	@action
	closeFulfillRequestModal(modal) {
		modal?.actions?.closeModal();
		this.openFulfillRequestModal = false;
	}

	/**
	 * Closes the generate document modal and resets related state.
	 * If document regeneration with e-signature is enabled and a new active document ID is provided,
	 * it updates the auto-refresh subscription for the requested document or refreshes the signature status,
	 * depending on the e-sign integration flag.
	 *
	 * @action
	 * @param {boolean} hasChanges - Indicates if the send document operation is successful.
	 * @param {string|number} newActiveDocumentId - The ID of the new active document, if any.
	 */
	@action
	closeGenerateDocumentModal(hasChanges, newActiveDocumentId) {
		this.openGenerateDocumentModal = false;
		this.isRegenerateDocRequest = false;
		this.openGenerateModalInViewMode = false;
		if (this.isSignedDocRequest && ((newActiveDocumentId && newActiveDocumentId !== this.activeDocument?.id) || hasChanges)) {
			if (hasChanges) {
				this.handleActiveDocumentResponse({ id: newActiveDocumentId, status: '', meta: { status: PENDING } });
			} else {
				this.refreshSignatureStatus();
			}
		}
	}

	@action
	toggleMoreInfo() {
		if(!this.isCardExpanded && !this.loadReqItemMoreInfo.lastPerformed?.isSuccessful){
			this.loadReqItemMoreInfo.perform();
		}

		this.isCardExpanded = !this.isCardExpanded;
	}

	@action
	applyBrStates() {
		let updatedState = this.args.serviceRequest.brFieldStates?.edit_service_item || {};

		this.brRequestedItems.hidden = updatedState.hidden;
		this.brRequestedItems.editable = updatedState.editable;

		this.brFulfillRequestState = this.args.serviceRequest.brFieldStates?.fulfill_request;
	}

	@(task(function* () {
		const options = { method: 'GET' };
		const srCustomAttachmentsUrl = this.intl.formatMessage(
		  SR_CUSTOM_ATTACHMENT_FIELDS_URL,
		  { srId: this.args.serviceRequest.id, reqItemId: this.args.reqItem.id }
		);
		try {
		  const customAttachmentFields = yield this.fetch.request(srCustomAttachmentsUrl, options);
		  this.store.pushPayload({ 'attachment': customAttachmentFields.custom_attachment_fields });

		  // remember which records were pushed so we can unload them later
		  customAttachmentFields.custom_attachment_fields.forEach(attachment => {
		    if (attachment?.id != null) this._pushedCustomAttachmentIds.add(String(attachment.id));
		  });

		  return customAttachmentFields;
		} catch (_) {
		  this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		  return {};
		}
	}).drop()) fetchCustomAttachmentFields;

	@(task(function* () {
		let options = {
			method: 'GET'
		}
		let requestedItemsShowUrl = this.intl.formatMessage(SR_REQUESTED_ITEM_SHOW_URL, {srId: this.args.serviceRequest.id, reqItemId: this.args.reqItem.id});
		let response = yield this.fetch.request(`${requestedItemsShowUrl}?view=more_info`, options).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		// Fetch custom attachment fields and push to store
		if(this.customAttachmentFeatureEnabled) {
			this.fetchCustomAttachmentFields.perform();
		}

		this.reqItemMoreInfo = response.requested_item;
		this.reqItemModelInfo = this.store.peekRecord('requested-item', this.reqItemMoreInfo.id)

		//attachment components written in a way which needs ember modal, so pushing to store
		this.store.pushPayload({attachments : this.reqItemMoreInfo.attachments})
		let attachmentIds = this.reqItemMoreInfo.attachments?.map(attachment => attachment.id);
		this.attachments = this.store.peekAll('attachment').filter(({id}) => attachmentIds.includes(parseInt(id)));
		set(this.reqItemModelInfo , 'attachments', this.attachments);
		//cloud file handling
		this.store.pushPayload({cloudFiles : this.reqItemMoreInfo.cloud_files})
		let cloudFileIds = this.reqItemMoreInfo.cloud_files?.map(file => file.id);
		this.cloudFiles = this.store.peekAll('cloud-file').filter(({id}) => cloudFileIds.includes(parseInt(id)));
		set(this.reqItemModelInfo , 'cloudFiles', this.cloudFiles);

		if (this.currentAccount.hasFeature('business_rules')) {
			this.executeBRonItemFields(response);
		}
	}).drop()) loadReqItemMoreInfo;

	/**
	 * Handles the logic for updating the component state based on the active document response.
	 * @param {Object} response - The response object for the active document.
	 */
	handleActiveDocumentResponse(response) {
		const { id, status, meta } = response || {};
		if (!id) {
			// document generation is not initiated yet
			this.activeDocument = {};
			this.setEsignProcessStatus(true, false, null);
			return;
		}
		this.activeDocument = response;
		if (this.pollingTries === MAX_RETRIES || ([FAILED, LIMIT_REACHED, ESIGN_EMAIL_VALIDATION_FAILED].includes(meta?.status))) {
			this.activeDocument.status = FAILED; // meta status is priority over the status
			// The request has failed in generation or at hello sign end
			this.setEsignProcessStatus(true, false, this.activeDocument.status);
			let errorMessageKey;
			if (meta?.status === LIMIT_REACHED) {
				errorMessageKey = 'fs.module_admin.document_templates.limit_reached';
			} else if (meta?.status === ESIGN_EMAIL_VALIDATION_FAILED){
				errorMessageKey = 'fs.module_admin.document_templates.esign_invalid_email';
			} else {
				errorMessageKey = 'fs.errors.something_went_wrong';
			}
			this.flashMessages.danger(this.intl.t(errorMessageKey));
		} else if (meta?.status === PENDING) {
			this.activeDocument.status = meta.status; // meta status is priority over the status
			// There is a request initiated and the pdf is being generated we show a pending state (transient state)
			this.setEsignProcessStatus(false, true, this.activeDocument.status);
		} else if (!status || status === DEFAULT || MKP_ESIGN_VALID_STATUSES.includes(status)) {
			// Document generation may be initiated but the signature request has not been sent yet
			// status should be visible if it is signature initiation failed
			this.setEsignProcessStatus(true, false, status === SIGNATURE_INITIATION_FAILED ? SIGNATURE_INITIATION_FAILED : null);
		} else {
			// The signing request has been successfully sent to hello-sign we show the signature list
			this.setEsignProcessStatus(true, true, this.activeDocument.status);
			this.isSignRequestSuccess = !MKP_ESIGN_VALID_STATUSES.includes(this.activeDocument.status);
			if (status === COMPLETED && this.isPollingInProgress) {
				// to refresh the conversations list
				this.pubsub.trigger('ticketDetails-refreshConversations--pubsubEvent');
				this.isPollingInProgress = false;
			}
		}
	}

	/**
	 * Fetches the active requested document from the backend as a task.
	 * @returns {Object} The response object for the active document.
	 */
	@(task(function* () {
		const url = `tickets/${this.args.serviceRequest.id}/requested_items/${this.args.reqItem.id}/active-requested-document`;
		try {
			const response = yield this.fetch.request(url, { method: 'GET' });
			this.handleActiveDocumentResponse(response);
			return response;
		} catch (error) {
			console.error(error);
			return {};
		}
	})).keepLatest() fetchActiveDocument;

	/**
	 * This method polls the backend to get the status of the signing process
	 * - We internally generate the pdf and send it to hello sign so due to this delay
	 * - Polling this endpoint gives the following states
	 *  1. if there is any esigning request in progress
	 *  2. If there is a request initiated and the pdf is being generated we show a pending state (transient state)
	 *  3. If the signing request has been successfully sent to hello-sign we show the signature list
	 */
	@(task(function* (timer = POLLING_INTERVAL) {
		this.isSignRequestSuccess = false;
		yield timeout(timer);
		const response = yield this.fetchActiveDocument.perform();
		if (response?.meta?.status === PENDING && (this.pollingTries < MAX_RETRIES)) {
			this.pollingActiveDocument.perform(timer * 1.5);
			this.pollingTries += 1;
			this.isPollingInProgress = true;
		} else {
			this.pollingActiveDocument.cancelAll();
		}
	}).keepLatest()) pollingActiveDocument;

	/**
	 * This task is used to updated the SR item status/stage
	 */
	@(task(function* (reqParams) {
		let srId = this.args.reqItem.ticket.id;
		let reqItemUpdateStageUrl = this.intl.formatMessage(
			SR_REQUESTED_ITEM_STAGE_UPDATE_URL,
			{ srId, reqItemId: this.args.reqItem.id }
		);
		let options = {
			method: 'PATCH',
			body: reqParams,
		};
		yield this.fetch
			.request(reqItemUpdateStageUrl, options)
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}).drop()) updateReqStage;

	executeBRonItemFields(response) {
		const hiddenItemFields = response.business_rules?.hidden_req_item_fields?.[this.args.reqItem.id] || [];
		const disableItemFields = response.business_rules?.non_editable_item_fields?.[this.args.reqItem.id] || [];

		hiddenItemFields.forEach((fieldName) => delete this.reqItemMoreInfo.custom_fields[fieldName]);

		if(hiddenItemFields.includes('attachment_ids')) {
			this.showAttachments = false;
		}
		if(disableItemFields.includes('attachment_ids')) {
			this.reqItemModelInfo.brFieldStates = {
				attachment_ids: {
					editable: false
				}
			};
		}
	}

  @action
  editItem() {
		this.toggleEditItemModal = !this.toggleEditItemModal;
  }

	@action
	onUpdate() {
		this.flashMessages.success(this.intl.t("fs.tickets.requested_items.edit.success", {itemName: this.args.reqItem.item.name}));
		this.loadReqItemMoreInfo.lastPerformed?.isSuccessful && this.loadReqItemMoreInfo.perform();
		this.toggleEditItemModal = false;
		const hasAttachmentUpdate = this.args.reqItem.attachments?.length || this.srForm.hasCustomAttachmentFieldUpdatedInSr;
		this.args.updateAttachmentListState?.(hasAttachmentUpdate, 'SR');
		this.srForm.setHasCustomAttachmentFieldUpdatedInSr(false);
	}

	@action
	afterAttachmentDeleted() {
		this.args.updateAttachmentListState?.(true);
	}

	@action
	afterCustomFieldAttachmentDeleted() {
		this.args.updateAttachmentListState?.(true);
		this.loadReqItemMoreInfo.perform();
	}

	getStatus(key) {
		if (SIGNATURE_STATUS_BADGE_MAPPING[WARNING].includes(key)) return WARNING;
		if (SIGNATURE_STATUS_BADGE_MAPPING[ERROR].includes(key)) return ERROR;
		return SUCCESS;
	}

	/**
	 * The method is to enable the send-via-docu-sign button and also to toggle between the view modes
	 */
	@action
	setEsignProcessStatus(enable, isViewMode, statusKey) {
		this.disableDocGenBtn = !enable;
		this.docGenViewMode = isViewMode;
		if (statusKey) {
			this.requestStatusInfo = {
				msg: (statusKey !== FAILED) ? this.intl.t(SIGNATURE_STATUS_TRANSLATIONS_MAPPING[statusKey]) : this.intl.t(`fs.module_admin.document_templates.${statusKey}`),
				status: this.getStatus(statusKey),
				info: statusKey === SIGNATURE_INITIATION_FAILED && (
					SIGNATURE_STATUS_INFO_TRANSLATIONS_MAPPING[this.activeDocument.error_code]
						? this.intl.t(SIGNATURE_STATUS_INFO_TRANSLATIONS_MAPPING[this.activeDocument.error_code], { app_name: this.esignProvider?.name })
						: this.intl.t(SIGNATURE_STATUS_INFO_TRANSLATIONS_MAPPING.generic_error)
				),
			}
		} else {
			this.requestStatusInfo = null;
		}
	}

	@(task(function* (stageId) {
		if (stageId !== REQUESTED_ITEM_STAGE_KEY_BY_VALUE.CANCELLED) {
			yield this.updateReqStage.perform({ stage: stageId });
		}
		this.args.reqItem.reload();
	}).drop()) refreshRequestedItem;

	@action
	refreshSignatureStatus(stageId) {
		if (this.isSignedDocRequest) {
			this.pollingActiveDocument.perform();
			if (stageId) {
				this.refreshRequestedItem.perform(stageId);
			}
		}
	}

	@action
	fetchReqItemMoreInfo() {
		if (this.isCardExpanded) {
			this.loadReqItemMoreInfo.perform();
		}
	}

	/**
	 * Checks whether the SR's checklist has unchecked mandatory items.
	 * If so, sets validation error state, opens the checklist widget in the sidebar,
	 * and returns true (meaning the caller should abort its action).
	 */
	_isChecklistValidationBlocked(updateFromEditForm) {
		if (!this.shouldShowChecklist || !this.checklistData || this.checklistView.getSrDisabled(this.args.reqItem.id)) return false;
		if (!this.checklistView.hasMandatoryUnchecked(this.checklistData)) {
			this.checklistView.clearValidationError();
			this.checklistView.requestViewChecklist(this.args.reqItem.id);
			return false;
		}
		if (!updateFromEditForm) {
			this.checklistView.setValidationError(this.args.reqItem.id);
			this.checklistView.requestViewChecklist(this.args.reqItem.id);
			this.widgetsSidebar.triggerWidgetIcon({
				id: CHECKLIST,
				widgetId: WIDGET_ID_BY_NAME[CHECKLIST],
				isAccordion: true,
			});
		}
		this.flashMessages.danger(this.intl.t('fs.tickets.checklist.fulfilment_failed'));
		return true;
	}

	/**
	 * Called by StageDropdown before changing stage. Blocks Fulfilled (regular) /
	 * Delivered (loaner) if mandatory checklist items are unchecked.
	 * @returns {boolean} true if the stage change should be blocked
	 */
	@action
	onBeforeStageChange(stageId, updateFromEditForm) {
		const fulfilledStageId = this.isReqItemLoaner
			? LOANER_REQUESTED_ITEM_STAGE_KEY_BY_VALUE['DELIVERED']
			: REQUESTED_ITEM_STAGE_KEY_BY_VALUE['FULFILLED'];
		if (stageId === fulfilledStageId) {
			return this._isChecklistValidationBlocked(updateFromEditForm);
		}
		return false;
	}

	@action
	onFulfillClick() {
		if (this._isChecklistValidationBlocked()) return;
		this.openFulfillRequestModal = true;
	}

	@action
	onClickGenerate(isRegen) {
		if (this._isChecklistValidationBlocked()) return;
		if (isRegen && this.isSignedDocRequest) {
			this.showRegenConfirmModal = true;
		} else {
			this.isRegenerateDocRequest = isRegen;
			this.openGenerateDocumentModal = true;
		}
	}

	@action
	onViewDocument() {
		this.openGenerateDocumentModal = true;
		this.openGenerateModalInViewMode = true;
	}
	
	@action
	onConfirmRegenerate() {
		this.isRegenerateDocRequest = true;
		this.showRegenConfirmModal = false;
		this.openGenerateDocumentModal = true;
	}

	@action
	onClickAttachment(attachment) {
		this.args.onClickAttachment(this.reqItemModelInfo, attachment);
	}

	willDestroy() {
		super.willDestroy?.();
		if (this.isSignedDocRequest) {
			this._requestedItemRts.unsubscribe(this.args.reqItem.id);
		}
		this._requestedItemRts.unsubscribeChecklist(this.args.reqItem.id);

		//  unload only the attachment records we pushed
		if (this.args.clearCustomAttachmentsOnDestroy) {
			for (const id of this._pushedCustomAttachmentIds) {
				this.store.peekRecord('attachment', id)?.unloadRecord();
			}
			this._pushedCustomAttachmentIds.clear();
		}
	}
}

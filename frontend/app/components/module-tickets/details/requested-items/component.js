import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { ITEM_TYPE_MAPPING_KEY_BY_VALUE } from 'freshservice/constants/service-requests/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

const GENERIC_ERROR = 'fs.errors.something_went_wrong';
const DETAILS_TAB = 'details';

class BrRequestedItems {
	@tracked hidden = null;
	@tracked editable = true;
}

export default class ModuleTicketsDetailsRequestedItemsComponent extends Component {
  @service store;
  @service flashMessages;
  @service intl;
  @service currentUser;
  @service currentAccount;
  @service fetch;
  @service documentTemplates;
  @service requestedItems;
  @service checklistView;

  @tracked model = null;
  @tracked modelLength = 0;
  @tracked deleteRequestedItemModalOpen = false;
  @tracked reqItemToDelete = null;
  @tracked showAddItemModal = false;
  @tracked brRequestedItems = new BrRequestedItems();
  @tracked esignApps;

  @extendForMSP(EXTENSION_TYPE.PARENT) srWorkspaceFilter = {};
  moreInfoText = this.intl.t('fs.common.more_info');
  hideInfoText = this.intl.t('fs.common.hide_info');
  hardwareCITypeId;
  consumbaleCITypeId;
  eSignatureLimitReached;
  docFulfillmentSettings;

  get showAddItemBtn() {
    return this.hasEditPermission
    && !this.brRequestedItems.hidden // Show add button only if no BR is configured to hide
    && !this.serviceRequest.archived
    && !this.isALoanedSR
    // BR configured to show "add-items" can only override restrictions due to approval status
    && (this.serviceRequest.isActiveSR || this.brShowRequestedItemsExecutable);
  }

	get brShowRequestedItemsExecutable() {
		// Execute show "add-items" BR only on active tickets
		return this.serviceRequest.isActive && this.brRequestedItems.hidden === false;
	}

  get showAddItemBtnInList() {
    return (this.modelLength > 0) && this.showAddItemBtn;
  }

  get isALoanedSR() {
    return this.model?.firstObject?.item.item_type.id == ITEM_TYPE_MAPPING_KEY_BY_VALUE['LOANER'];
  }

  get serviceRequest() {
    return this.args.model;
  }

  get hasEditPermission() {
    return this.currentUser.hasScopedAbilities(['edit_ticket_properties'], this.serviceRequest);
  }

  get canUserFulfillSR() {
    return !this.args.model.isSharedWithoutModuleAccess && this.currentUser.hasAbility('manage_tickets') && this.currentUser.hasAbility('manage_ci');
  }

  constructor() {
    super(...arguments);
    this.loadData(true);
    this.applyBrStates();
  }

  @(task(function* (initialLoad = false) {
    const ticketId = this.serviceRequest.id;
    let itemsArray;

    try {
      const { records, meta } = yield this.requestedItems.loadRequestedItems(ticketId, initialLoad);
      itemsArray = records;
      this.hardwareCITypeId = meta.hardware_ci_type_id;
      this.consumbaleCITypeId = meta.consumable_ci_type_id;
      this.eSignatureLimitReached = meta?.e_signature_limit_reached || false;
    } catch (_e) {
      this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
    }

    this.model = itemsArray;
    this.modelLength = this.model.length;
    this.args.afterRequestedItemsFetch?.();
  }).drop()) loadRequestedItemsList;

  @(task(function* () {
		//All the association records are unloaded in willDestroy of the form.
		//Need to remove its relationship, else it tries to delete the unloaded records
		this.reqItemToDelete.set('customFields', null);

    yield this.reqItemToDelete.destroyRecord({
      adapterOptions: {
        ticket_id: this.serviceRequest.id,
      }
    })
    .then(() => {
      this.deleteRequestedItemModalOpen = false;
      this.flashMessages.success(this.intl.t('fs.tickets.requested_items.delete.success'));
			this.model.removeObject(this.reqItemToDelete);
      this.args.updateAttachmentListState?.(true, 'SR');
      this.checklistView.requestedItemDeleted(this.reqItemToDelete);
      this.reqItemToDelete = null;
      this.updateModelLength();
    })
    .catch(this.handleError.bind(this));
  }).drop())
  deleteRequestedItem;

  @(task(function* () {
    if (!this.esignApps) {
      this.esignApps = yield this.store.findAll('esign-app');
    }
  })) loadEsignApps;

  @(task(function* () {
    const hasDocumentReqItems = this.model.some(reqItem => reqItem?.item.item_type.id === ITEM_TYPE_MAPPING_KEY_BY_VALUE['DOCUMENT']);
    if (this.model.length === 0 || !hasDocumentReqItems) return;

    try {
      const response = yield Promise.all([
        this.loadEsignApps.perform(),
        this.documentTemplates.getFulFillmentSettings.perform(this.serviceRequest.id)
      ]);
      this.docFulfillmentSettings = response[1];
      this.setDocFulFillmentSettingsDataOnReqItem();
    } catch {
      this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
    }
  }).drop()) loadEsignProviderSettings;

  setDocFulFillmentSettingsDataOnReqItem() {
    this.model.forEach(requestedItem => {
      const reqItemFulfillmentSettings = this.docFulfillmentSettings[requestedItem.item.id];
      const esignAppId = reqItemFulfillmentSettings?.resolved_esign_app_id;
      const esignProvider = esignAppId ? this.store.peekRecord('esign-app', esignAppId) : null;
      // Since we are updating the requested item model attributes directly via seperate api,
      // the below approach ensure the record is not in dirty/changed state in the store,
      // so this data won't get sent during req item update
      this.store.push({
        data: {
          id: requestedItem.id,
          type: 'requested-item',
          attributes: {
            esignAppId: reqItemFulfillmentSettings?.resolved_esign_app_id,
            esignDocument: reqItemFulfillmentSettings?.esign_document
          }
        }
      });
      // 'esignProvider' is a belongsTo relationship, not an attribute, so we setting it seperately here
      requestedItem.set('esignProvider', esignProvider);
    });
  }

  @(task(function* () {
    try {
      yield this.loadRequestedItemsList.perform(...arguments);
      yield this.loadEsignProviderSettings.perform();
    } catch (e) {
      this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
    }
  }).drop()) loadRequestedItemsWithEsignProvider;

  @action
  loadData() {
    this.loadRequestedItemsWithEsignProvider.perform(...arguments);
  }

  @action
  deleteRequestedItemAction(reqItem) {
    this.reqItemToDelete = reqItem;
    this.deleteRequestedItemModalOpen = true;
  }

  @action
  didUpdateContent() {
    if (this.args.currentTab.name === DETAILS_TAB) {
      this.loadData();
    }
  }

  @action
  closeAddItemModal(modal) {
    modal?.actions?.closeModal();
    this.showAddItemModal = false;
  }

  @action
  onReqItemCreateCallback(reqItem) {
    let requestedItem = this.store.peekRecord('requested-item', reqItem.id);
    this.model.addObject(requestedItem);

    this.loadEsignProviderSettings.perform();

    this.flashMessages.success(this.intl.t('fs.tickets.requested_items.add_item_success'));

    this.closeAddItemModal();
    this.updateModelLength();
    this.args.updateAttachmentListState?.(requestedItem.attachments?.length, 'SR');
  }

  @action
  applyBrStates() {
		let updatedState = this.serviceRequest.brFieldStates?.add_service_item || {};

    this.brRequestedItems.hidden = updatedState.hidden;
		this.brRequestedItems.editable = updatedState.editable;
  }

  @action
  onClickAttachment(...args) {
    this.args.onClickAttachment(...args);
  }

  async updateModelLength() {
    // reload model to update SLA
    await this.store.findRecord('ticket', this.serviceRequest.id, { reload: true });

    this.modelLength = this.model.length;
    // Hook to update reqItemsCount in parent component.
    this.args.updateReqItemsCount?.(this.model.length);
  }

  handleError(e) {
    if(e.code === HTTP_STATUS_CODES.Forbidden || e.code === HTTP_STATUS_CODES.NotFound) {
      this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
    } else {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    }
  }

}

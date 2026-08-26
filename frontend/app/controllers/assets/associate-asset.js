
import Controller from "@ember/controller";
import { computed, action } from "@ember/object";
import { task } from 'ember-concurrency';
import { inject as service } from "@ember/service";
import { A, isArray } from '@ember/array';
import { tracked } from "@glimmer/tracking";
import { MarketplaceConstants } from "freshservice/constants/marketplace-util";
import { IFRAME_CHANNEL_LIST, IFRAME_EVENTS } from "freshservice/constants/iframe";

export default class AssociateAssetController extends Controller {
    queryParams = ['isLoaner', 'entityId', 'moduleName', 'assetTypeId', 'requesterId'];

    @service currentUser;
    @service currentAccount;
    @service fetch;
    @service intl;
    @service router;
    @service marketplaceAdapter;
    @service flashMessages;
    @service iframe;

    // query params
    isLoaner = null;
    entityId;
    moduleName;
    assetTypeId;
    requesterId;
    @tracked sidePaneVisible;
    @tracked displayIdsAssociated;
    @tracked associateAssetModal;
    @tracked toggleAssetModel = false;
    @tracked ticketRequester;
    @tracked assetsToAssociate = A([]);
    @tracked sendSelectedAsRecord = false;

    @computed('fetchRequester.lastPerformed.isFinished')
    get initialized() {
        return this.requesterId ? this.fetchRequester?.lastPerformed?.isFinished : true; 
    }

    get filterExistingAssociatedAssets() {
        return isArray(this.displayIdsAssociated) ? this.displayIdsAssociated.map(displayId => ({ display_id: displayId })) : [];
    }

    get isLoanerServiceRequest() {
        return this.isLoaner ? true : false;
    }

    // Requester's asset option should not be shown for deactivated/forgotten user
    get canShowRequesterAssetOption() {
		return this.ticketRequester && !this.ticketRequester.deleted && !this.ticketRequester.forgotten && !this.ticketRequester.isSystem;
	}

    get assetOptionIdToSelect() {
        return this.isLoanerServiceRequest ? +this.assetTypeId
                : (this.canShowRequesterAssetOption ? this.ticketRequester.id : "all");
    }

    get assetListFilterParams() {
        let filterType = this.isLoanerServiceRequest ? 'loaner_filter' : 'ticket_filter';
        return `filter_type=${filterType}&ticket_id=${this.entityId}`;
    }

    get requesterFilterOptions() {
        return this.canShowRequesterAssetOption ? {
            id: this.ticketRequester.id,
            label: this.intl.t('fs.tickets.assets.requester_assets', {requester: this.ticketRequester.name}),
            value: "requester_id"
        } : null;
    }

    constructor() {
        super(...arguments);
        this.router.on('routeDidChange', this, this.onRouteChange);
        this.iframe.registerIframeEvent(IFRAME_CHANNEL_LIST.ASSET_ASSOCIATION, {
            [IFRAME_EVENTS.OPEN]: this.onAssetAssociateModalOpen,
            [IFRAME_EVENTS.UPDATED]: this.onAssetAssociateUpdate
        });
    }

    @action
    onAssociateAssetModalInit(associateAssetModal) {
        this.associateAssetModal = associateAssetModal;
    }

    @action
    onAssetAssociateModalOpen(payload) {
        this.sidePaneVisible = true;
        this.toggleAssetModel = true;
        this.displayIdsAssociated = payload.displayIds;
        this.sendSelectedAsRecord = payload.sendSelectedAsRecord || false;
        this.associateAssetModal?.fetchAssetData.perform(1, true);
    }

    @action
    onAssetAssociateUpdate(payload) {
        MarketplaceConstants.eventMap[this.moduleName] && this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.moduleName]["assetAssociated"] });
        this.displayIdsAssociated = payload.displayIds;
    }

    @(task (function* () {
        yield this.store.findRecord('user', this.requesterId).then(user => this.ticketRequester = user);
    }).drop()) fetchRequester;

    @action
    onRouteChange() {
        this.requesterId && this.fetchRequester.perform();
    }

    @action
    onAssetAssociate(assetsToAssociate) {
        const payload = assetsToAssociate.map(asset => ({ id: asset.asset_id, displayId: asset.display_id, name: asset.name }));
        this.iframe.triggerEvent(IFRAME_EVENTS.UPDATED, payload);
        this.closeAssetModal(false);
    }

    @action
    onD42AssetAssociate(associationData) {
        this.iframe.triggerEvent(IFRAME_EVENTS.UPDATED, associationData);
        this.closeAssetModal(false);
    }

    @action
    closeAssetModal(added) {
        this.toggleAssetModel = false;
        this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE, { added });
    }

    willDestroy() {
        this.iframe.destroyIframeEvents();
    }
}

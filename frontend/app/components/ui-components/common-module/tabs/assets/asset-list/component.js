import Component from '@glimmer/component';
import { inject as service  } from '@ember/service';
import { action } from "@ember/object";
import { tracked } from '@glimmer/tracking';
import { handleMkpAppUpdateStatus } from 'freshservice/constants/common/details/tabs/assets';
import { ENTITY_TYPE } from 'freshservice/constants/workload';
import { TICKET_STATUSES, RESOLVED_STATES } from 'freshservice/constants/ticket';

export default class EntityDetailsAssetListComponent extends Component {
    @service currentAccount;
    @service currentUser;
    @service marketplaceAdapter;
    @service('appLoaded') appLoadedService;
    @tracked linkedAsset = null;
    // take action for cloud assets
    @tracked showTakeActionModal = false;
    @tracked cloudDiscoveryAppUpdated = false;
    @tracked cloudDiscoveryAppInstalled = false;
    @tracked selectedAppId;

    constructor() {
        super(...arguments);
        if(this.isCloudTakeActionVisible)
            this.appLoadedService.addHandler(this.onInitHandler);
    }

    get entityModel() {
        return this.args.entityModel
    }

    get allowAssetModification() {
        return !this.entityModel.archived;
    }

    get isTakeActionDisabled() {
        return !this.cloudDiscoveryAppUpdated || !this.cloudDiscoveryAppInstalled;
    }

    // When linkedAsset is fulfilledRequest, used in ticket module
    get canFulfillSR() {
       return this.args.permissions.assets.edit && this.currentUser.hasAbility("manage_ci") && this.allowAssetModification;
    }

    get isTicketClosed() {
        return RESOLVED_STATES.includes(TICKET_STATUSES[this.entityModel.currentStatus]);
    }

    get isCloudTakeActionVisible() {
        return (
            this.currentAccount.hasTempFeature('itam_deprecated_cloud_actions') &&
            this.currentUser.hasAbility('manage_ci') && this.args.moduleName === ENTITY_TYPE.TICKET && 
            (this.entityModel.isIncident || this.entityModel.isMajorIncident) && !this.isTicketClosed
        );
    }

    @action
    onInitHandler() {
        handleMkpAppUpdateStatus(this.marketplaceAdapter, this.args.moduleName, (installed, updated, appId) => {
            this.cloudDiscoveryAppInstalled = installed;
            this.cloudDiscoveryAppUpdated = updated;
            this.selectedAppId = appId;
        });
    }

    @action
    onRemoveAsset(linkedAsset) {
        this.args.removeAsset(linkedAsset);
    }

    @action
    isDetachBtnDisabled(linkedAsset) {
        const editPermission = this.args.permissions.assets.edit;
        const assetEditable = linkedAsset.configItem?.get?.('assetPermission');
        if (this.canFulfillSR || (this.args.canViewCmdb && editPermission && assetEditable && this.allowAssetModification))
            return false;
        return true;
    }

    @action
    onCloudAssetTakeAction(asset) {
        if(this.isTakeActionDisabled || !asset.configItem?.get?.('isCloudActionSupported')) return;
        this.linkedAsset = asset;
        this.showTakeActionModal = true;
    }
}

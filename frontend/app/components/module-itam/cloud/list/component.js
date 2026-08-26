import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { handleMkpAppUpdateStatus } from 'freshservice/constants/common/details/tabs/assets';

export default class ModuleItamCloudAssetListView extends Component {
    @service('assets') assetsService;
    @service currentAccount;
    @service currentUser;
    @service marketplaceAdapter;
    @service('appLoaded') appLoadedService;
    @service intl;
    
    resetSelectionCallback;
    @tracked showTakeActionModal = false;
    @tracked selectedRows;
    @tracked cloudDiscoveryAppUpdated = false;
    @tracked cloudDiscoveryAppInstalled = false;
    @tracked selectedAppId;

    get isTakeActionSupported() {
        return this.selectedRows?.length && this.selectedRows[0].isCloudActionSupported;
    }

    get isCloudTakeActionVisible() {
        return (
            this.currentAccount.hasTempFeature('itam_deprecated_cloud_actions') && 
            this.selectedRows?.length && this.currentUser.hasAbility('manage_ci')
        );
    }

    constructor() {
        super(...arguments);
        if(this.currentAccount.hasTempFeature('itam_deprecated_cloud_actions'))
            this.appLoadedService.addHandler(this.onInitHandler);
    }

    @action
    onInitHandler() {
        handleMkpAppUpdateStatus(this.marketplaceAdapter, this.args.moduleConfig.module, (installed, updated, appId) => {
            this.cloudDiscoveryAppInstalled = installed;
            this.cloudDiscoveryAppUpdated = updated;
            this.selectedAppId  = appId;
        });
    }

    @action
    onAssetTakeAction(resetSelectionCallback) {
        let areMultipleRowsSelected = this.selectedRows.length > 1;
        if(!this.isTakeActionSupported || areMultipleRowsSelected || !this.cloudDiscoveryAppInstalled || !this.cloudDiscoveryAppUpdated) return;
        this.showTakeActionModal = true;
        this.resetSelectionCallback = resetSelectionCallback;
    }

    @action
    rowSelectionCallback(selectedRows) {
        this.selectedRows = selectedRows;
    }

    resetTableRows() {
        this.resetSelectionCallback?.();
        this.selectedRows = [];
    }

    @action
    closeTakeAction() {
        this.showTakeActionModal = false;
        this.resetTableRows();
    }

    willDestroy() {
        super.willDestroy(...arguments);
        this.showTakeActionModal = false;
        this.resetTableRows();
    }

    @action
    getTakeActionTooltipText() {
      if (this.selectedRows.length > 1) {
        return this.intl.t('fs.assets.take_action.multiple_not_allowed');
      }
      
      if (!this.isTakeActionSupported) {
        return this.intl.t('fs.assets.take_action.not_supported');
      }
      
      if (!this.cloudDiscoveryAppInstalled) {
        return this.intl.t('fs.assets.take_action.install_required');
      }
      
      if (!this.cloudDiscoveryAppUpdated) {
        return this.intl.t('fs.assets.take_action.update_required');
      }
      
      return "";
    }
}

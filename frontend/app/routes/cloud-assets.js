import Route from '@ember/routing/route';

import { inject as service } from '@ember/service';
import { MODULE_CONFIG } from 'freshservice/constants/assets/cloud-assets-list-view';
import { MODULE_CONFIG as DEFAULT_MODULE_CONFIG } from 'freshservice/constants/assets/asset-list-view';

import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { setModuleTab } from 'freshservice/utils/set-module-tab';

export default class CloudAssetsIndexRoute extends Route {
    @service intl;
    @service flashMessages;
    @service currentAccount;
    @service currentUser;
    @service('assets') assetsService;

    beforeModel(transition) {
        // Permission check for the index route
        if (!this.currentUser.hasAbility('view_ci') || !this.currentAccount.hasFeature('cmdb')) {
            this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
            transition.abort();
            this.transitionTo('dashboard.show', 'default');
            return;
        }
        
        // register the module config here
        this.assetsService.registerModuleConfig(MODULE_CONFIG);

        // If navigated to /a/cloud-assets then redirect to /a/cloud-assets/view
        // If /a/cloud-assets/<viewName> is re-loaded then redirect to index route instead. 
        if (transition?.targetName === EMBER_ROUTES.cloudAssets.index.name || transition?.targetName === MODULE_CONFIG.viewRoute) {
            this.transitionTo(MODULE_CONFIG.viewIndexRoute, { queryParams: transition?.to?.queryParams });
        }

        // set module as active in the side navbar
        if(transition?.from !== null || window.selected_tab?.length === 0) {
            setModuleTab(transition.targetName);
        }
    }

    deactivate() {
        // Resetting to default config
        this.assetsService.registerModuleConfig(DEFAULT_MODULE_CONFIG, true);
    }
}

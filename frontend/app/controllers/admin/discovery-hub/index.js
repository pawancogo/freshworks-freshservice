import MarketplaceAppsController from '../marketplace/apps';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class DiscoveryHubController extends MarketplaceAppsController {
    @service flashMessages;
    @service intl;
    appInstallCbk;

    @action
    onAppSelect(app, appInstallCbk) {
        this.name = app.name;
        this.id = app.id;
        this.route = 'app';
        this.setupGalleryView();
        this.appInstallCbk = appInstallCbk;
    }

    _marketplaceEventHandler(data) {
        let { event_type: eventType } = data;
        if ( eventType === 'install' || eventType === 'update' ) {
            this.galleryAppView = false;
            const transKeySuffix = eventType === 'install' ? 'app_installed' : 'app_updated';
            this.flashMessages.success(this.intl.t(`fs.cloud_management.integration.${transKeySuffix}`));
            this.appInstallCbk?.();
        }
        super._marketplaceEventHandler(data);
    }

    _galleryRouteChange() {
        // overriding this function to avoid router url to be updated
        return;
    }
}
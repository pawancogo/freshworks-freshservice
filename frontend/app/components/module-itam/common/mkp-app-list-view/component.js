import Component from '@glimmer/component';
import { action } from '@ember/object';
import { EMBER_MODULE_URLS } from 'freshservice/utils/common';
import { tracked } from '@glimmer/tracking';
import { setProperties } from '@ember/object';

export default class ModuleItamCommonMkpAppListViewComponent extends Component {
    marketplaceGallery = `/${EMBER_MODULE_URLS.marketplace_gallery}`;
    @tracked galleryAppView = false;

    @action
    toggleAppGalleryView(){
        this.galleryAppView = !this.galleryAppView;
    }

    @action
    beforeGalleryLoad() {
        this.args?.toggleMkpApp(this.selectedMarketPlaceApp, this.onAppInstall);
    }

    @action
    onAppInstall() {
        this.args.mkpApps.forEach(app => {
            if ( app.id === this.selectedMarketPlaceApp.id ) {
                setProperties(app, {
                    installed: true,
                    enabled: true
                });
            }
        });
    }

    @action
    handleClick(app) {
        if(app.installed && !app.enabled) return;
        this.selectedMarketPlaceApp = app;
        return app.update_url ? this.args?.toggleMkpApp(this.selectedMarketPlaceApp, this.onAppInstall) : this.toggleAppGalleryView();
    }
}

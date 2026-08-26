
import Controller from '@ember/controller';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { IFRAME_CHANNEL_LIST, IFRAME_EVENTS } from 'freshservice/constants/iframe';

export default class CloudAssetsTakeActionController extends Controller {
    queryParams = ['assetId', 'assetName', 'assetDisplayId', 'appId'];
    @service iframe;
    @tracked toggleTakeActionModal = false;

    @tracked assetId;
    @tracked assetDisplayId;
    @tracked assetName;
    @tracked appId;

    constructor() {
        super(...arguments);
        this.iframe.registerIframeEvent(IFRAME_CHANNEL_LIST.CLOUD_TAKE_ACTION, {
            [IFRAME_EVENTS.OPEN]: this.onTakection
        });
    }
    
    @action
    onTakection({assetId, assetName, assetDisplayId, appId}) {
        this.assetId = assetId;
        this.assetName = assetName;
        this.assetDisplayId = assetDisplayId;
        this.appId = appId;
        this.toggleTakeActionModal = true;
    }

    @action
    onCloseTakeAction() {
        this.toggleTakeActionModal = false;
        this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE);
    }

    willDestroy() {
        this.iframe.destroyIframeEvents();
    }
}

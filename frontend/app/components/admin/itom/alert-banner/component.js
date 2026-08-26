import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { AMS_UTILS } from 'freshservice/utils/ams-utils';

export default class AdminItomAlertBannerComponent extends Component {

    @service router;

    get hasImage() {
        return this.args.imgPath && this.args.imgPath.length;
    }

    get hasButton() {
        return this.args.btnText && this.args.btnText.length;
    }

    /**
     * handles the links provided for translations which could not be handled through router transition
     * directly. Listening to on click event and making router transitions if its needed without having
     * full page reload.
     * @param {Object} event 
     */
	@action
	bannerDescLinkRouteHandler(event) {
		AMS_UTILS.handleRoutesForAnchorTags.call(this, event);
	}
}

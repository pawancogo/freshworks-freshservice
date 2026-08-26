import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ApiV1DeprecationModalComponent extends Component {
    @service currentAccount;

    //deprecate_api_v1 = true api v1 are deprecated and show deprecated content
    //api_v1_restricted = true account is new signup and should be allowed to use api v1 endpoints
    get modalBodyContent() {
        if (this.currentAccount.hasTempFeature('deprecate_api_v1') && this.currentAccount.hasTempFeature('api_v1_restricted')) {
            return "portal_designer.api_v1_deprecation.modal_api_v1_deprecated";
        } else {
            return "portal_designer.api_v1_deprecation.modal_body";
        }
	}
}

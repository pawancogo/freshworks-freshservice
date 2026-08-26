import CurrentUser from 'freshservice/services/current-user';
import { inject as service } from '@ember/service';

export default class MSPCurrentUser extends CurrentUser {
    @service currentAccount;

    get canIncludeGlobalWsForScopedPrivileges() {
        return this.currentAccount.hasTempFeature('msp_client_acl');
    }
}
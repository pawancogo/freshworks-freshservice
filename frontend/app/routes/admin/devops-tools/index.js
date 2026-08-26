import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class AdminDevopsToolsIndexRoute extends Route {
    @service currentAccount;
    @service flashMessages;

    beforeModel(transition) {
        const hasDevopsToolPrivilege = this.currentAccount.hasFeature('devops_platform') && this.currentUser.hasAbility('admin_tasks');
        if (!hasDevopsToolPrivilege) {
            this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
            transition.abort();
            openUrl('admin_home');
        }
    }
}

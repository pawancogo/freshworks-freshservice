import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { hasStatusPageAccess } from 'freshservice/utils/status-page';
import { getWorkspaceIdFromPath } from 'freshservice/utils/workspace';

export default class StatusPagesRoute extends Route {
  @service flashMessages;
  @service currentAccount;
  @service currentUser;
  @service router;
  @service intl;
  @service workspaces;

  async beforeModel(transition) {
    // Check access permissions for all status pages routes
    const workspaceId = getWorkspaceIdFromPath() || this.currentAccount.currentWorkspaceId;
    if (!hasStatusPageAccess(this.currentAccount, this.currentUser, this.workspaces, workspaceId)) {
      transition.abort();
      this.router.transitionTo('dashboard.index');
      this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
      return;
    }
  }
}
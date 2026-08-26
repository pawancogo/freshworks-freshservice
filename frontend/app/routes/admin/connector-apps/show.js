import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class ConnectorAppsShowRoute extends Route {
  @service currentAccount;
  @service currentUser;
  @service flashMessages;

  beforeModel(transition) {
    const canNotAccessConnectorApps = !(this.currentAccount.hasFeature('connector_apps') && this.currentUser.hasAbility('manage_account'));
    if (canNotAccessConnectorApps) {
      this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));

      transition.abort();
      this.transitionTo('admin.connector-apps.index');
      return;
    }
  }
}

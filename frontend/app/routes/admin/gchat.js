import Route from "@ember/routing/route";
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class GchatRoute extends Route{
  @service currentAccount;
  @service currentUser;
  @service flashMessages;
  @service intl;
  @service fetch;

  get hasAccess() {
    return this.currentUser.hasAbility('admin_tasks');
  }

  get modelFetchUrl() {
    return 'gchat';
  }

  get hasGchatIntegrationAccess() {
    return (
      this.currentAccount.hasTempFeature('conversational_support_in_gchat_channel') &&
      this.currentAccount.hasTempFeature('exai_gchat_integration_exception')
    );
  }

  async beforeModel(transition) {
    if(!this.hasAccess){
      transition.abort();
      this.transitionTo('index');
      this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
      return;
    }

    if (!this.hasGchatIntegrationAccess) {
      transition.abort();
      openUrl('admin_home');
      return;
    }

    const response = await this.fetch.request(this.modelFetchUrl).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      openUrl('admin_home');
    });

    if(!response) {
      return;
    }
    /* eslint-disable ember/no-controller-access-in-routes */
    this.controllerFor('admin.gchat').set('model', response);
    this.transitionTo(`admin.gchat.${response.installed ? 'settings' : 'install'}`);
  }
}


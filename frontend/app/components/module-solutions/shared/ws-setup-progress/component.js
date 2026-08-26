import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { computed, action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';

export default class WsSetupProgressComponent extends Component {
  @service router;
  @service flashMessages;
  @service fetch;
  @service intl;
  @service currentAccount;
  @service currentUser;
  constructor() {
    super(...arguments);
    
    if(this.currentUser.isWsOnboardingEnabled) {
      this.loadWsProgress.perform();
    }
  }

  @tracked wsProgressCompleted = null;
  @tracked exitSetupModalActive = false;
  @tracked openBanner = true;
  @tracked currentWorkspaceId = null;

  @(task(function* () {

    yield this.fetch.request('admin/getting-started/progress',	{
      method: 'GET'
    }).then((res) =>	{
      this.wsProgressCompleted = res.percentage_completed;
      this.currentWorkspaceId = res.current_workspace_id;
    }).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });

	}).drop())
	loadWsProgress;

  @computed('openBanner', 'wsProgressCompleted', 'currentWorkspaceId')
  get showBanner() {
    let closeProgressBannerKey = `close-progress-banner::${this.currentAccount.id}::${this.currentWorkspaceId}`;
    return this.currentUser.isWsOnboardingEnabled && this.openBanner && this.wsProgressCompleted && !localStorage.getItem(closeProgressBannerKey);
  }

  _closeBanner() {
    this.openBanner = false;
    let closeProgressBannerKey = `close-progress-banner::${this.currentAccount.id}::${this.currentWorkspaceId}`;
    localStorage.setItem(closeProgressBannerKey, true);
  }

  @action
  closeBanner(){
    this.exitSetupModalActive = false;
    this._closeBanner();
  }

  @action
  continueSetup(){
    this._closeBanner();
    document.getElementById('triggerOnboarding')?.click();
  }
}
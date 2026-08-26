import FreddyConfigState from 'freshservice/Class/freddy/config-state';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import TimeUtil from 'freshservice/utils/time-util';
export default class FreddyConfigsAiAgentRolloutBannerComponent extends FreddyConfigState {
  @service intl;
  @service currentAccount;
  @service flashMessages;
  @service moment;
  @service dateTimeFormats;
  @service fetch;

  @tracked showLaunchConfirmationModal = false;

  get shouldShowBanner() {
    return this.currentAccount.portalTestingConfig?.testing_mode && this.currentAccount.portalTestingConfig?.enabled && this.currentAccount.hasFreddyConfig('virtual_agent_portal_enabled');
  }

  get userCount() {
    return this.currentAccount.portalTestingConfig?.testing_group?.users?.length;
  }

  get startDate() {
    const dateString = this.currentAccount.portalTestingConfig?.testing_group?.start_date;
    const format = this.dateTimeFormats.getFormat['dateWithoutDay'];
    return TimeUtil.formatDate(dateString, format, this.moment);
  }

  @action
  launchToEveryone() {
    const url = `/itil/portals/${this.currentAccount.portalId}/va/launch`;
    const options = {
      method: 'POST',
    };

    this.fetch.request(url, options, true)
      .then(() => {
        this.flashMessages.success(this.intl.t('fs.servicebot.controlled_rollout.launchall.ai_agent_launch_success'));
      })
      .catch(() => {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      })
      .finally(() => {
        this.showLaunchConfirmationModal = false;
      });
  }
}
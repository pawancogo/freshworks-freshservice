import Component from '@glimmer/component';
import { action } from '@ember/object';
import { reads } from "macro-decorators";
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { URLS } from 'freshservice/constants/app-constants';  

export default class JourneyUserWidgetComponent extends Component {
  @service intl;
  @reads ('args.user') user;
  @tracked userWidgetOpened;
  @tracked viewText;
  @tracked currentJourneyOwner;
  @tracked arrow = "chevron-down";

  get userTypeLabel() {
    let labelKey = this.args.type === 'requester' ? 'fs.common.requester_info': 'fs.common.request_for';
    return this.intl.t(labelKey);
  }

  get profileLink() {
    if (this.user?.id) {
      return this.intl.formatMessage(URLS.USER_PROFILE_URL, {user: this.user.id});
    }
    return null;
  }

  get email() {
    return this.user?.primaryEmail || this.user?.email;
  }
  
  constructor() {
    super(...arguments);
    this.initializePage();
  }

  initializePage() {
    this.userWidgetOpened = false;
    this.viewText = this.intl.t('fs.common.view_more');
    this.currentJourneyOwner = this.journeyRequest?.owner || {};
  }

  /**
   * This method is to toggle the requester widget to show more details
   */
  @action
  toggleWidgetState() {
    this.userWidgetOpened = !this.userWidgetOpened;
    this.viewText = this.userWidgetOpened ? this.intl.t('fs.common.view_less') : this.intl.t('fs.common.view_more');
    this.arrow = this.userWidgetOpened ? "chevron-up" : "chevron-down";
  }
}
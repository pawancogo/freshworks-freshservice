import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { next } from '@ember/runloop';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';
import { SIMILAR_TICKET_SUGGESTER_LEARN_MORE_URL } from 'freshservice/constants/freddy-ai';
import { shouldShowStsConsentBanner } from 'freshservice/utils/freddy-configs/sts-consent-checks';
export default class FreddyConfigsStsConsentBannerComponent extends Component {
  @service intl;
  @service currentAccount;
  @service flashMessages;

  @tracked showCopilotConfirmationPopup = false;
  @tracked stsBannerChanged = false;

  learnMoreHref = SIMILAR_TICKET_SUGGESTER_LEARN_MORE_URL;

  get reactWidgetComponentMap() {
    return REACT_COMPONENTS_MAP.copilotSTSConsentEnablePopup;
  }

  get shouldSTSShowConsentBanner() {
    return shouldShowStsConsentBanner(this.currentAccount) && !this.stsBannerChanged;
  }

  @action
  setupBanner(element) {
    this.bannerElement = element;
    // Notify parent container to trigger highlight
    next(() => {
      if (this.args.onBannerMounted) {
        this.args.onBannerMounted();
      }
    });
  }

  @action
  onGetItClick() {
    this.showCopilotConfirmationPopup = true;
  }

  @action
  handleConfirmationOpenChange(isOpen) {
    this.showCopilotConfirmationPopup = isOpen;
  }

  @action
  eventLifecycleCallback() {}


  @action
  onConfirmationProceed() {
    this.flashMessages.success(this.intl.t('freddy_configs.similar_ticket_suggester_banner.success_message'));
    this.currentAccount.overrideAccountAttribute('similar_incident_suggester_enabled', true);
    this.currentAccount.overrideAccountAttribute('geo_limitation_consent', true);
    this.showCopilotConfirmationPopup = false;
    this.stsBannerChanged = true;
  }
}

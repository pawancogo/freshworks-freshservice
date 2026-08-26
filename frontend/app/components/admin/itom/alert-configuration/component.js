import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { MODULE_URLS } from 'freshservice/utils/common';
export default class AdminItomAlertConfigurationComponent extends Component {

  adminHomeUrl  = `/${MODULE_URLS.admin_home}`;

  @service currentAccount;
    @service intl;

  @tracked sidebarId;

    get breadcrumbs() {
        return  [
            {
                title: this.intl.t("fs.ams.admin.alert_rules"),
                testId: 'alert-rules-title'
            }
        ];
    }

  constructor() {
    super(...arguments);
    const locationHash = window.location.hash;
    const hashValue = locationHash.slice(1, locationHash.length);
    this.isAutomatedGroup = this.currentAccount.hasFeature('display_alert_intelligence');
    this.sidebarId = (locationHash?.length) ? (!this.isAutomatedGroup && (hashValue !== 'alert-rules')) ? 'no-content' : hashValue : 'alert-rules';
  }

  @action
  tabChange(value) {
    this.sidebarId = (!this.isAutomatedGroup && (value !== 'alert-rules')) ? 'no-content' : value;
  }
}
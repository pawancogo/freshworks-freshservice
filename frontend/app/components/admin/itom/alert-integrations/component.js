import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { MODULE_URLS } from 'freshservice/utils/common';
export default class AdminItomAlertIntegration extends Component {

  adminHomeUrl  = `/${MODULE_URLS.admin_home}`;

  @service currentAccount;
  @service intl;

  get breadcrumbs() {
    return  [
        {
            title: this.intl.t("fs.ams.admin.alert_integration.title"),
            testId: "alert-integration-title"
        }
    ];
}

  @action
  tabChange(value) {
    this.sidebarId =  value;
  }
}

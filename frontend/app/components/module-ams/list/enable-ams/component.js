import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { MODULE_URLS } from 'freshservice/utils/common';
import { SUPPORT_ARTICLE_LINKS } from 'freshservice/constants/ams/common';
import { URLS } from 'freshservice/constants/ams/common';
export default class ModuleAmsListEnableAmsComponent extends Component {

  @service intl;
  @service fetch;
  @service flashMessages;

	supportArticleLink = SUPPORT_ARTICLE_LINKS.INTEGRATION;
  adminHomeUrl = MODULE_URLS.admin_home;

  @action
  activateAMS(){
    let url = this.fetch.host + URLS.ACCOUNTS;
    this.fetch.request(url, { method: 'POST' }, true)
      .then(() => {
      this.flashMessages.success(this.intl.t('fs.ams.ams_enabled'), {
        onDestroy() {
          /**
           * TODO: This should be ember route transition. If we do ember transition the header side menu alert icon is not loading.
           * So full page refresh. We have to remove once side menu converter to ember component.
           */
          window.location.reload();
        }
      });
    }).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });
  }
  
}

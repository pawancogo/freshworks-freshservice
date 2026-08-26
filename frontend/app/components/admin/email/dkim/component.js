import Component from "@glimmer/component";
import { inject as service } from '@ember/service';

import { MODULE_URLS } from 'freshservice/utils/common';
import { URLS } from 'freshservice/constants/admin/email/dkim';

export default class AdminEmailDkimComponent extends Component {
  @service intl;

  emailSettingsUrl = MODULE_URLS.email_configs;
  supportChannelsUrl = MODULE_URLS.support_channels;
  adminHomeUrl = MODULE_URLS.admin_home;
  setupUrl = URLS.SETUP_URL;
  dmarcPolicyUrl = URLS.DMARC_POLICY;

  get breadcrumbs() {
	return  [
		{
			title: this.intl.t("fs.module_admin.email.configs.title"),
			testId: 'email-configs',
			href: "/" + this.emailSettingsUrl
		},
		{
			title: this.intl.t("fs.module_admin.email.configs.dkim.authentication"),
			testId: 'dkim-authentication'
		}
	];
}
}

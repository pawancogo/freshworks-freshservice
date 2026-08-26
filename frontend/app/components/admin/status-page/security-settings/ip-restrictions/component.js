import Component from "@glimmer/component";
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

import { IP_LIMIT, DISABLED_ADD_TOOLTIP } from 'freshservice/constants/admin/status-page/security-settings';

/**
 * @description This component is used to render IP restrictions section
 * @param statusPage<Object> status-page model
 * Ex:
 * <Admin::StatusPage::SecuritySettings::IpRestrictions
 * 	@statusPage={{@model}}
 * />
 */
export default class AdminStatusPageSecuritySettingsIPRestrictionsComponent extends Component {
	@service intl;

	@reads('args.statusPage') statusPage;
	@reads('args.statusPage.settings.ip_ranges') ipRanges;

	ipLimit = IP_LIMIT;

	@tracked isIPRestrictAllowed;

  constructor() {
    super(...arguments);
		this.disableAddTooltip = this.intl.t(DISABLED_ADD_TOOLTIP);
		this.isIPRestrictAllowed = !!this.ipRanges.length;
  }

	/**
	 * @description This action is triggered to show/hide the ip ranges component
	 * @param {boolean} isAllowed
	 */
	@action
	toggleIpRestrictionSwitch(isAllowed) {
		this.isIPRestrictAllowed = isAllowed;
		if(!this.isIPRestrictAllowed) {
			while(this.ipRanges.length) {
				this.ipRanges.removeAt(this.ipRanges.length - 1);
			}
		}
	}
}

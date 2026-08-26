import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

import { SIDE_BAR } from 'freshservice/constants/admin/status-page/security-settings';
import { buildStatusPageBreadcrumbs } from 'freshservice/utils/modules/status-page/common';

/**
 * @description This component is used to render the security settings page
 * @param @model<Object> status-page model
 * Ex:
 * <Admin::StatusPage::SecuritySettings
 * 	@model={{this.statusPage}}
 * />
 */
export default class StatusPageSecuritySettingsComponent extends Component {
	@service intl;
	@service router;
	@service currentAccount;

	@reads('args.model') statusPage;
	@reads('router.currentRoute.name') currentRouteName;

	sidebar = SIDE_BAR;

    get breadcrumbs() {
	return buildStatusPageBreadcrumbs(
		'SECURITY_SETTINGS',
		this.currentRouteName,
		this.intl,
		{
			workspaceId: this.currentAccount.currentWorkspaceId,
			statusPageId: this.args.model.id,
		}
	);
  }
}

import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { buildStatusPageBreadcrumbs } from 'freshservice/utils/modules/status-page/common';

export default class AdminStatusPageEmbedsWidgetsDetailsComponent extends Component {
	@service intl;
	@service router;
	@service currentAccount;
	@reads('args.model') widgetModel;
	@reads('router.currentRoute.name') currentRouteName;

	get pageTitlePath() {
		return this.widgetModel?.isNew
			? 'fs.status_page.status_embeds.widget.new'
			: 'fs.status_page.status_embeds.widget.edit';
	}

	get breadcrumbs() {
		return buildStatusPageBreadcrumbs(
			'EMBED_DETAILS',
			this.currentRouteName,
			this.intl,
			{
				dynamicTitle: this.intl.t(this.pageTitlePath),
				workspaceId: this.currentAccount.currentWorkspaceId,
				statusPageId: this.args.statusPageModel.id,
			}
		);
	}
}

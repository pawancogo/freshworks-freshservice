import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { getDomainName } from 'freshservice/utils/status-page/create';
import { getWorkspaceIdFromPath } from 'freshservice/utils/workspace';

export default class StatusPagesCreate extends Route {
	templateName = 'admin/status-page-create';

	@service flashMessages;
	@service currentUser;
	@service store;
	@service workspaces;
	@service currentAccount;
	@service router;
	@service intl;
	queryParams = {
		count: { refreshModel: true }
	};

	model(params) {
		const domainName = getDomainName(this.currentAccount.full_domain);
		const storeRecord = {
			name: this.currentAccount.accountName,
			domain: domainName,
			private: false,
		};
		// Count = number of status pages in the workspace.
		// Suffix uses the next number, so increment count by 1.
		// If count is missing, default to 1.
		const suffix = `-${(Number(params?.count ?? 0) + 1)}`;
		const workspaceId = getWorkspaceIdFromPath() || this.currentAccount.currentWorkspaceId;
		const currentWsName = this.workspaces.getWorkspaceObjectById(
			workspaceId
		)?.name;
		storeRecord.name = `${this.currentAccount.accountName}-${currentWsName}${suffix}`;
		storeRecord.domain = `${domainName}-${currentWsName.replace(/ /g, '-')}${suffix}`;
		return this.store.createRecord('status-page', storeRecord);
	}
	setupController(controller, model, transition	) {
		super.setupController(controller, model);
		const isLimitReached = transition?.to?.queryParams?.limitReached;
		controller.set('isLimitReached', isLimitReached ?? false);
	}
}
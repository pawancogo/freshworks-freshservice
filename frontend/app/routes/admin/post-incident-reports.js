import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { isITWorkspaceType } from 'freshservice/utils/workspace';

const WS_PATTERN = /ws\/(\d+)/;
export default class PostIncidentReportsRoute extends Route {
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;
	@service workspaces;
	@service router;

	get workspaceId() {
		return (
			this.currentAccount.currentWorkspaceId ||
			workspaceUrlPrefix(true)?.match(WS_PATTERN)?.[1]
		);
	}

	get isITWorkspace() {
		return isITWorkspaceType(
			this.workspaces.getWorkspaceObjectById(this.workspaceId)
		);
	}

	async beforeModel(transition) {
		const canAccess =
			this.currentAccount.hasFeature('major_incident') &&
			this.currentUser.hasAbility('manage_pir_templates') &&
			this.isITWorkspace;

		if (!canAccess) {
			transition.abort();
			this.router.transitionTo('dashboard.index');
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			return;
		}
	}
}

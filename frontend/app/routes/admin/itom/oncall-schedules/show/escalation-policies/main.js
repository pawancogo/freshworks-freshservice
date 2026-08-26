import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class EscalationPoliciesMainRoute extends Route {
	@service intl;
	@service router;
	@service currentAccount;
	@service('agents-groups') agentsGroupsService;
	@service('oncall-schedule') oncallScheduleService;
	@service('module-fields') moduleFieldsService;

	get isMultiWorkspaceMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get workspaceId() {
		return this.isMultiWorkspaceMode && (this.currentAccount.currentWorkspaceId || GLOBAL_WORKSPACE_DISPLAY_ID);
	}

	get otherAssetList() {
		return [
			this.modelFor('admin.itom.oncall-schedules.show'),
			this.oncallScheduleService.libPhoneNumberTaskInstance,
			this.agentsGroupsService.taskInstance,
			this.moduleFieldsService.fetchModuleFields.perform('ticket', false, this.workspaceId)
		]
	}

	buildRouteInfoMetadata() {
		return {activeTab: 'escalation-policies'};
	}
}

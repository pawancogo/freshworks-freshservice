import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { VISIBILITY_VALUE } from 'freshservice/constants/dashboard/fields';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import {	isITWorkspaceType} from 'freshservice/utils/workspace';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
export default class CurrentAccountService extends Service {
	@service currentUser;
	@service currentAccount;
	@service intl;
	@service store;
	@service flashMessages;
	@service workspaces;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	includeGlobalWorkspaceInPrivilegedWorkspaces = false;

	hasTeamDashboardFeature = this.currentAccount.hasFeature('team_dashboard');

	requiredModulesForAgents = ['all_tickets', 'all_problems', 'all_changes', 'all_releases'];

	get gamificationFeature() {
		return this.currentAccount.hasFeature('gamification') && this.currentAccount.hasFeature('gamification_enable');
	}

	get freshvisualsFeature() {
		return this.currentAccount.hasFeature('freshvisuals');
	}

	canCreateDashboard() {
		if(this.hasTeamDashboardFeature){
			if( this.currentUser.hasAbility('manage_team_dashboards')){
				if(this.currentAccount.isSingleWsMode){
					return !this.currentUser.isBusinessAgent;
				}
				else if(this.currentAccount.isMultiWorkspaceMode){
					if(this.currentUser.isBusinessAgent && this.workspaces.getCurrentUserNonITWorkspaces(false).length > 0){
						return true;
					}
					else if(!this.currentUser.isBusinessAgent){
						return true;
					}
				}
			}
			return false;
		}
	}

	canEditDashboard(dashboard) {
		if(!dashboard.isShared) {
			return true;
		}

		return this.hasTeamDashboardFeature && this.canEditAndDelete(dashboard);
	}

	canDeleteDashboard(dashboard) {
		if (!dashboard.isShared) {
			return false;
		}
		return this.canEditAndDelete(dashboard);
	}

	canEditAndDelete(dashboard) {
		// NEED TO HANDLE FOR VISIBILITY VALUE WORKSPACE AND GROUPS
		// CHECKING WORKSPACE LEVEL PREVILEGE FOR MULTI WORKSPACE ACCOUNT AND ACCOUNT LEVEL FOR SINGLE WORKSPACE
		if(this.currentUser.hasAbilities(['manage_team_dashboards'], (this.currentAccount.isSingleWsMode || dashboard.visibility == VISIBILITY_VALUE.ALL) ? GLOBAL_WORKSPACE_DISPLAY_ID : dashboard.workspace_id)){
			// BUSINESS AGENTS SHOULD NOT BE ALLOWED TO EDIT/ DELETE DASHBOARDS IN SINGLE WS MODE
			if (this.currentAccount.isSingleWsMode) {
				return !this.currentUser.isBusinessAgent;
			}
			if(this.currentAccount.isMultiWorkspaceMode){
				// BUSINESS AGENTS ARE NOT ALLOWED TO EDIT DASHBOARDS IN IT WORKSPACE
				// BUT ALLOWED IN ALL OTHER WORKSPACES
				if (dashboard.visibility == VISIBILITY_VALUE.WORKSPACE) {
					return !(this.currentUser.isBusinessAgent && isITWorkspaceType(this.workspaces.getWorkspaceObjectById(dashboard.workspace_id)));
				} else if(dashboard.visibility == VISIBILITY_VALUE.GROUP){
					// USER ARE ALLOWED TO EDIT DASHBOARDS OF GROUPS OF WORKSPACES ONLY IF THEY MANAGE TEAM DASHBOARD IN RESPECTIVE WORKSPACE
					let workspaceId = this.store.peekRecord('group', parseInt(dashboard.group_id))?.workspaceId;
					const allWorkspaceIds = this.currentUser.getPrivilegedWorkspaces('manage_team_dashboards', this.includeGlobalWorkspaceInPrivilegedWorkspaces).map(workspace => workspace.id);
					return !(this.currentUser.isBusinessAgent && workspaceId && isITWorkspaceType(this.workspaces.getWorkspaceObjectById(workspaceId))) && allWorkspaceIds.includes(workspaceId + '');
				}
				else {
					return true;
				}
			}
		}
		else {
			return false;
		}
	}

	isRoundRobinEnabled() {
		return this.currentUser.hasAbility('manage_agent_availability') &&
			this.currentAccount.hasFeature('round_robin') &&
			(this.store.peekAll('group').filter(group => group.autoTicketAssign).length > 0);
	}

	hasGroupForAgentAvailabilityWidget() {
		const accountRoundRobinGroups = this.store.peekAll('group').filter(group => group.autoTicketAssign && !this.currentUser.unaccessibleSecretGroups.includes(+group.id));
		const userRoundRobinGroups = accountRoundRobinGroups.filter(group => this.currentUser.groups.includes(+group.id));

		// in ESM we are directly fetching groups with workspaces in which user has agent availability & manage user privilege expect restricted groups.
		let manageAgentAvailWsIds = this.currentUser.getPrivilegedWorkspaces('manage_agent_availability', this.includeGlobalWorkspaceInPrivilegedWorkspaces).map(workspace => +workspace.id);
		let manageUserWsIds = this.currentUser.getPrivilegedWorkspaces('manage_agents', this.includeGlobalWorkspaceInPrivilegedWorkspaces).map(workspace => +workspace.id);
		let accessibleGroupWithBothPriv = accountRoundRobinGroups.some(group => manageAgentAvailWsIds.includes(group.workspaceId) && manageUserWsIds.includes(group.workspaceId));
		if (accessibleGroupWithBothPriv) return true;

		let userAsccessibleGroupWithAgentAvailPriv = userRoundRobinGroups.some(group => manageAgentAvailWsIds.includes(group.workspaceId));
		return userAsccessibleGroupWithAgentAvailPriv;
	}

	reorderWidgetsInVisibleOrder(widgets) {
		return widgets.toArray().sort((a,b) => {
			if(a.y < b.y) return -1;
			else if(a.y > b.y) return 1;
			else {
				if(a.x < b.x) return -1;
				return 1;
			}
		})
	}
}

import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from "@ember/service";

import ENV from 'freshservice/config/environment';
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';
import { API_URLS, REQUEST_INTERVAL_MS, GLOBAL_WORKSPACE_DISPLAY_ID, WORKSPACE_STATES } from 'freshservice/constants/workspace/common';

export default class AdminModuleWorkspacesEditComponent extends Component {
	@service fetch;
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service router;
	@service store;
	@service flashMessages;

	@tracked workspaceAgents = [];
	@tracked reminderSent = false;
	@tracked approvalCancelled = false;
	// User inputs in edit ws form are sanitized in the backend, and should get reflected in the page only post save.
	// Hence below line is added to avoid direct model modification from form inputs.
	@tracked workspaceModelData = {...this.args.model.toJSON()};

	globalSettingsRoute = `${ENV.workspacePath}${GLOBAL_WORKSPACE_DISPLAY_ID}${ADMIN_ROUTE}`;
	isCurrentWorkspaceNotGlobal = this.currentAccount.isSingleWsMode || this.currentAccount.currentWorkspaceId != GLOBAL_WORKSPACE_DISPLAY_ID;
	isLocalWSAndMultiWSMode = !this.router.currentRoute.queryParams.from_index && this.isCurrentWorkspaceNotGlobal && (!this.currentAccount.isSingleWsMode);
    
	get reminderKey() {
		return `workspace_reminder_sent_${this.args.model.id}`;
	} 

	get breadcrumbs() {
		if (this.isLocalWSAndMultiWSMode) {
			return [
				{
					id: 'workspace-settings',
					title: this.intl.t('fs.workspaces.workspace_settings'),
					testId: 'workspace-settings'
				}
			];
		} else {
			const breadcrumbs = [];
			
			breadcrumbs.push({
				id: 'manage-workspaces',
				title: this.intl.t('fs.workspaces.manage_workspaces'),
				linkToPjax: {
					transitionTo: { name: 'admin.workspaces.index' }
				},
				testId: 'go-to-workspaces'
			});
			
			breadcrumbs.push({
				id: `workspace-${this.workspaceModelData.id}`,
				title: this.workspaceModelData.name,
				testId: 'current-workspace'
			});
			
			return breadcrumbs;
		}
	}

	get isRestrictedWSForUser() {
		return this.workspaceModelData.restricted && this.currentUser.hasAbility('manage_workspace', GLOBAL_WORKSPACE_DISPLAY_ID) && !Object.values(this.workspaceAgents).some(wsAgent => wsAgent.id === this.currentUser.userId);
	}

	get hasViewAgentPrivilege() {
		return this.currentUser.hasAbility('view_agents', this.args.model.id);
	}

	get wsSettingsRoute() {
		return `${ENV.workspacePath}${this.args.model.id}${ADMIN_ROUTE}`;
	}

	get isDraftWS() {
		return this.args.model.state === WORKSPACE_STATES.DRAFT;
	}

	get showApprovalBanner() {
		return this.currentUser.isPlayGod && this.workspaceModelData.approvalRequired && !this.approvalCancelled;
	}

	constructor() {
		super(...arguments);
		this.getWorkspaceAgentsList.perform();
		this.getWorkspaceData.perform();
		this.checkReminderStatus();
	}

	@(task(function* () {
		yield this.fetch.request(this.intl.formatMessage(API_URLS.GET_WORKSPACE_AGENTS_URL, { workspaceId: this.args.model.id }))
		.then((agentsData)=>{
			let workspaceAgents = {};
			if(agentsData) {
				agentsData.agents.forEach((agent)=>{
					workspaceAgents[agent.id] = {
						id: agent.id,
						name: agent.first_name + ' ' + (agent.last_name || ''),
						email: agent.email,
						avatarUrl: agent.avatar,
						license_type: agent.license_type,
						admin: agent.admin,
						isWorkspaceManager: agent.workspace_manager
					};
				});
			}
			this.workspaceAgents = workspaceAgents;
		});
	}).drop()) getWorkspaceAgentsList;

	@(task(function* () {
		try {
			const workspaceModel = yield this.store.findRecord('workspace', this.args.model.id, { reload: true })
			this.setWorkspaceModelData({...workspaceModel.toJSON()});
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) getWorkspaceData;

	checkReminderStatus() {
		let storedData = localStorage.getItem(this.reminderKey);
		if (storedData) {
			let data = JSON.parse(storedData);
			let now = new Date().getTime();
			if (now < data.expires) {
			  this.reminderSent = true; 
			} else {
			  localStorage.removeItem(this.reminderKey);
			  this.reminderSent = false;
			}
		}
	}

	@(task(function * () {
		let options = { method: 'PUT' };
		let url = API_URLS.SEND_REMINDER;
		yield this.fetch.request(this.intl.formatMessage(url, { workspaceId: this.args.model.id }), options)
		.then(()=>{
			let now = new Date().getTime();
			let expiresAt = now + REQUEST_INTERVAL_MS;
			let storageData = {
				expires: expiresAt
			};
			localStorage.setItem(this.reminderKey, JSON.stringify(storageData));
			this.reminderSent = true;
		});
	}).drop()) sendReminder;

	@(task(function* () {
		let options = { method: 'PUT' };
		let url = API_URLS.CANCEL_APPROVAL;
		yield this.fetch.request(
		  this.intl.formatMessage(url, { workspaceId: this.args.model.id }),
		  options
		)
		.then(()=>{
			this.flashMessages.success(this.intl.t("fs.workspaces.revoke_approval_request"));
			this.approvalCancelled = true;
			this.workspaceModelData.approvalRequired = false;
			this.args.model.reload();
		})
	  }).drop()) cancelApproval;

	@action
	setWorkspaceModelData(updatedData) {
		this.workspaceModelData = updatedData;
	}
}

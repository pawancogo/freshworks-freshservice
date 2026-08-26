import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { debounce } from '@ember/runloop';

import { API_URLS } from 'freshservice/constants/workspace/common';
import { getWorkspaceMemberConfig, getLeftPanelSectionConfig, GROWTHPLAN } from 'freshservice/constants/workspace/common';

export default class AdminModuleWorkspacesEditAgentsDetailsComponent extends Component {
	@service currentAccount;
	@service agentsGroups;
	@service fetch;
	@service store;
	@service currentUser;
	@service intl;
	@service router;

	@tracked showAddAgentsModal = false;
	@tracked workspaceAgentsList = this.args.workspaceAgents;
	@tracked filteredAgents = {};
	@tracked accountAdmins = {};
	@tracked wsAgentsIds;
	@tracked agentSearchText = '';
	@tracked activeSection;
	@tracked activeModal;
	@tracked workspaceMetaData;
	@tracked navMenuTop;
	@tracked worspaceWrapperTop;
	@tracked scrollY = 0;
	observer;

	constructor() {
		super(...arguments);
		this.getWorkspaceMetaData.perform();
	}

	get isWorkspaceAgentsAndGroupsTaskRunning() {
		return this.args.getWorkspaceAgentsList.isRunning || this.agentsGroups.isRunning;
	}

	get isGrowthPlan() {
		let currentPlan = this.currentAccount.subscription.subscription_plan;
		return GROWTHPLAN.includes(currentPlan);
	}

	get accountWideAdminDescription() {
		return this.intl.t('fs.workspaces.admin_section_desc');
	}

	get emptyStateMessage() {
		return this.intl.t('fs.workspaces.no_match_found', { search_term: this.agentSearchText });
	}

	get showSearchBar() {
		return !this.currentAccount.isSingleWsMode && this.args.hasViewAgentPrivilege;
	}

	get hideSectionCount() {
		return this.currentAccount.isSingleWsMode;
	}

	get memberConfig() {
		let { workspaceManagers, workspaceAgents, agentSearchText, intl } = this;
		return getWorkspaceMemberConfig({
			workspaceManagers,
			workspaceAgents,
			agentSearchText,
			intl,
			isSingleWsMode: this.currentAccount.isSingleWsMode,
			isRestrictedWSForUser: this.args.isRestrictedWSForUser,
			hasViewAgentPrivilege: this.args.hasViewAgentPrivilege
		});
	}

	get leftPanelSections() {
		let { showAccountAdmins } = this;
		let sectionConfig = getLeftPanelSectionConfig({
			showAccountAdmins,
			isSingleWsMode: this.currentAccount.isSingleWsMode,
			isRestrictedWSForUser: this.args.isRestrictedWSForUser,
			hasViewAgentPrivilege: this.args.hasViewAgentPrivilege
		});

		let panelList = this.memberConfig.filter((section) => {
			return sectionConfig[section.target].showSection;
		});
		// eslint-disable-next-line ember/no-side-effects
		this.activeSection = this.router.currentRoute.queryParams?.section || panelList[0]?.target || 'agent-list';
		return panelList;
	}

	get sections() {
		return this.memberConfig.filter((section) => {
			return  section.showSection && section.target !== 'account-admins';
		});
	}

	get showEmptyState() {
		return this.sections.length === 0 && !(this.showAccountAdmins && this.accountAdminsCount > 0);
	}

	get shouldShowAddAgents() {
		return this.hasManageAgentPrivilege && !this.args.isRestrictedWSForUser;
	}

	get hasManageAgentPrivilege() {
		return this.currentUser.hasAbility('manage_agents', this.args.workspaceModel.id);
	}

	get hasWorkspaceAgentsToShow() {
		return Object.entries(this.workspaceAgentsList).length > 0;
	}

	get accountAdminsCount() {
		return this.accountAdmins && Object.keys(this.accountAdmins).length;
	}

	get isSearchResultsShown() {
		return this.hasWorkspaceAgentsToShow && this.agentSearchText.length > 0;
	}

	get showAccountAdmins() {
		return this.args.hasViewAgentPrivilege && !this.args.workspaceModel.restricted && !this.currentAccount.isSingleWsMode;
	}

  /**
   * Condition to apply on expand button.
   * Non Restricted ws - check for view_agents privilege (atleast in global ws)
   * Restricted ws - check for view_agents privilege in current ws && user is ws leader
   */
  get canViewAgentsGroupsAndRoles() {
    // Non restricted workspace
    if (!this.args.workspaceModel.restricted) {
      return this.currentUser.hasAbility('view_agents', this.args.workspaceModel.id);
    }
    // Restricted workspace, user - not ws leader
      let checkIsPrivilegedMember = this.args.workspaceAgents[this.currentUser.userId];
    if (!checkIsPrivilegedMember) {
      return false;
    }
    // Restricted workspace, user - ws leader
    return this.currentUser.hasAbility('view_agents', this.args.workspaceModel.id, { excludeGlobalWS: true });
  }

	get canEditAgents() {
		return !this.isWorkspaceAgentsAndGroupsTaskRunning && this.hasManageAgentPrivilege &&
			(
				!this.args.workspaceModel.restricted ||
				(
				   this.args.workspaceModel.restricted &&
				   ((this.args.workspaceAgents[this.currentUser.userId] && this.hasManageAgentPrivilegeExceptGlobalWS)
				   )
				)
			);
	}

	get hasManageAgentPrivilegeExceptGlobalWS() {
		return this.currentUser.hasAbility('manage_agents', this.args.workspaceModel.id, { excludeGlobalWS: true });
	}

	get isWSLeader () {
		return this.args.workspaceAgents[this.currentUser.userId]?.admin;
	}

	get workspaceMemberList() {
		return this.agentSearchText?.length > 1
			? this.filteredAgents
			: this.args.workspaceAgents;
	}

	get workspaceManagers() {
		return Object.entries(this.workspaceMemberList).filter(([, member]) => member.isWorkspaceManager);
	}
	  
	get workspaceAgents() {
		return Object.entries(this.workspaceMemberList).filter(([, member]) => {
			return !member.isWorkspaceManager;
		});
	}

	get isRTL() {
		return this.currentUser.isRtl;
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	triggerSelectSection() {
		if (!this.isWorkspaceAgentsAndGroupsTaskRunning && this.activeSection) {
		  setTimeout(()=> this.selectSection(this.activeSection), 1000);
		} else {
		  requestAnimationFrame(() => this.triggerSelectSection());
		}
	}

	@(task(function* () {
		yield this.fetch.request(API_URLS.WORKSPACE_DATA_URL).then((workspaceData) => {
			this.workspaceMetaData = workspaceData;
			this.accountAdmins = workspaceData.account_admins;
			this.setWSAgentsAndAccountAdmins();
			this.router.currentRoute.queryParams?.section ? this.triggerSelectSection()
				: document.querySelector('.search-agents input')?.focus();
		});
	}).drop()) getWorkspaceMetaData;

	@action
	setWorkspaceAgents() {
		this.workspaceAgentsList = this.args.workspaceAgents;
		this.agentSearchText = '';
		this.setWSAgentsAndAccountAdmins();
	}

	setWSAgentsAndAccountAdmins() {
		this.wsAgentsIds = (this.workspaceAgentsList && Object.keys(this.workspaceAgentsList).map(id => Number(id))) || [];
	}

	@action
	searchAgents() {
		const filterMemberList = () => {
			const filterList = (entries) =>
				Object.fromEntries(
					entries.filter(([, data]) =>
						data.name.includes(this.agentSearchText) || data.email.includes(this.agentSearchText)
					)
				);
	
			let hasSearchText = this.agentSearchText.length > 1;
			// Agents
			const agentsEntries = Object.entries(this.args.workspaceAgents || {});
			this.filteredAgents = hasSearchText ? filterList(agentsEntries) : this.args.workspaceAgents;
	
			// Admins
			const adminsEntries = Object.entries(this.workspaceMetaData?.account_admins || {});
			this.accountAdmins = hasSearchText ? filterList(adminsEntries) : this.workspaceMetaData.account_admins;
		}
		debounce(this, filterMemberList, 300);
	}

	@action
	clearAgentSearch(e) {
		e.preventDefault();
		e.stopPropagation();
		this.agentSearchText = "";
		// Also clear the input field value
		const searchInput = document.querySelector('[data-test-id="search-ws-agents"] input');
		if (searchInput) {
			searchInput.value = '';
		}
		// Trigger search to reset filtered data
		this.searchAgents();
	}

	@action
	selectSection(section) {
		this.activeSection = section;
		const el = document.querySelector(`#${section}`);
		el.scrollIntoView({ container: 'nearest' });
	}

	@action
	openAgentModal(target) {
		this.showAddAgentsModal = true;
		this.activeModal = target;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.observer?.disconnect();
	}
}

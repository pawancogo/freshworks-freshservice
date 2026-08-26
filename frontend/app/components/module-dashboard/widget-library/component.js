import Component from '@glimmer/component';
import { set, action, computed } from '@ember/object';
import { WIDGET_LIBRARY, getWidgetType, WIDGET_TYPES } from 'freshservice/constants/dashboard/widget-library';
import { VISIBILITY_OPTIONS, VISIBILITY_OPTIONS_MULTI_WS, VISIBILITY_VALUE } from 'freshservice/constants/dashboard/fields';
import { inject as service } from '@ember/service';
import { isEqual } from '@ember/utils';
import { A as emberArray } from '@ember/array';
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject, unescapeHtml } from 'freshservice/utils/common';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { isITWorkspaceType } from 'freshservice/utils/workspace';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

const PROPLAN = ['Forest', 'Estate', 'ForestFeb2018', 'EstateFeb2018', 'Pro', 'Enterprise'];
const GROWTHPLAN = ['Starter', 'Growth', 'Blossom', 'Garden', 'BlossomFeb2018', 'GardenFeb2018', 'BusinessTeamPro']; // todo: @narendran categorise BusinessTeamPro before essentials signup.

export default class WidgetLibraryComponent extends Component {
	@service router;
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service dashboard;
	@service store;
	@service workspaces;

	visibilityWS = VISIBILITY_VALUE.WORKSPACE;
	visibilityGroup = VISIBILITY_VALUE.GROUP;
	canManageTeamDashboard = this.currentUser.hasAbility('manage_team_dashboards');

	@extendForMSP(EXTENSION_TYPE.PARENT)
	includeGlobalWorkspaceInPrivilegedWorkspaces = false;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get visibilityOptions() {
		let clonedVisibilityOptions = deepCloneNestedObject(this.currentAccount?.isMultiWorkspaceMode ? VISIBILITY_OPTIONS_MULTI_WS : VISIBILITY_OPTIONS);
		return translatePaths(clonedVisibilityOptions, this.intl);
	}

	get isAgentsGroupsRunning() {
		return this.args.isAgentsGroupsRunning;
	}

	get isDefaultDashboard() {
		return (this.args.model.isShared !== undefined) ? !this.args.model.isShared : false;
	}

	get formScope() {
		return { showErrorMessage: this.args.showErrorMessage };
	}

	get selectedWidgetTitle() {
		let widgetConfig = getWidgetType(this.args.selectedWidget.type);
		return this.intl.t(widgetConfig.title);
	}

	get selectedWidgetDesc() {
		let widgetConfig = getWidgetType(this.args.selectedWidget.type);
		return this.intl.t(widgetConfig.ariaLabel);
	}

	get liveWidgetsMaxCount() {
		let currentPlan = this.currentAccount.subscription.subscription_plan;
		let totalCount = 0;

		if (PROPLAN.includes(currentPlan)) {
			totalCount = 20;
		} else if (GROWTHPLAN.includes(currentPlan)) {
			totalCount = 15;
		} else if (isEqual('Sprout', currentPlan)) {
			totalCount = 10;
		}

		return totalCount;
	}

	@computed('args.widgets.[]')
	get widgetsVsAvailableWorkspaceIds() {

		let widgetsVsExistingWorkspaceIds = {};
		this.args.widgets?.forEach(widget => {
			if(widget.configData.workspaceId) {

				if (!widgetsVsExistingWorkspaceIds[widget.type]) {
					widgetsVsExistingWorkspaceIds[widget.type] = [];
				}
				widgetsVsExistingWorkspaceIds[widget.type].push(`${widget.configData.workspaceId}`);
			}
		});

		const allWorkspaceIds = this.workspaces.getCurrentUserWorkspaces(false).map(workspace => workspace.id);
		let widgetsVsAvailableWorkspaceIds = {};
		Object.keys(widgetsVsExistingWorkspaceIds).forEach(widgetType => {
			widgetsVsAvailableWorkspaceIds[widgetType] = widgetsVsExistingWorkspaceIds[widgetType].length
				&& allWorkspaceIds.filter(workspaceId => !widgetsVsExistingWorkspaceIds[widgetType].includes(workspaceId))
				|| allWorkspaceIds;
		})

		return widgetsVsAvailableWorkspaceIds;
	}

	get widgetLibrary() {
		let widgetLibrary = deepCloneNestedObject(WIDGET_LIBRARY);

		if(!this.isDefaultDashboard) {
			widgetLibrary = widgetLibrary.filter(widget => widget.type !== WIDGET_TYPES.achievements);
		}

		let widgetConstantHash = emberArray(widgetLibrary);
		let { scoreCard, barChart, donutChart, sla, avgResolution, avgFirstResponse} = WIDGET_TYPES;

		// Checking widget Limitation
		this.toggleCombinationWidgetLimitation(widgetConstantHash, [scoreCard, barChart, donutChart], (this.liveWidgetsCount >= this.liveWidgetsMaxCount) ? true : false);
		this.toggleCombinationWidgetLimitation(widgetConstantHash, [sla, avgResolution, avgFirstResponse], (this.ticketAnalyticsWidgetsCount >= 3) ? true : false);
		this.toggleCommonWidget(widgetConstantHash);
		this.toggleAgentAvailabilityLimitation(widgetConstantHash);

		// Feature check
		if (!this.dashboard.gamificationFeature) {
			let gamificationList = [2, 3];
			widgetConstantHash = widgetConstantHash.filter(item => !gamificationList.includes(item.type));
		}

		if(!this.dashboard.freshvisualsFeature) {
			let freshvisualsList = [7, 8, 9];
			widgetConstantHash = widgetConstantHash.filter(item => !freshvisualsList.includes(item.type));
		}

		// NOTE: Possible negative effect in CLS score -
		!this.isAgentsGroupsRunning && this.toggleAgentAvailability(widgetConstantHash);

		return widgetConstantHash;
	}

	toggleCombinationWidgetLimitation(widgetConstantHash, widgetTypeArray = [], booleanVal) {
		widgetConstantHash.forEach((widget) => {
			if (widgetTypeArray.includes(widget.type)) {
				set(widget, 'limitexceeded', booleanVal);
			}
		});

		return widgetConstantHash
	}

	toggleAgentAvailability(widgetConstantHash) {
		widgetConstantHash = emberArray(widgetConstantHash);
		if(!this.dashboard.isRoundRobinEnabled() || !this.dashboard.hasGroupForAgentAvailabilityWidget()) {
			widgetConstantHash.removeAt(widgetConstantHash.findIndex(constHash => constHash.name === 'agent-availability'))
		}
	}

	toggleAgentAvailabilityLimitation(widgetConstantHash) {
		let widgets = this.args.widgets;
		widgetConstantHash = emberArray(widgetConstantHash);
		let agentAvailability = widgetConstantHash.findBy('type', 4);

		set(agentAvailability, 'limitexceeded', (widgets.filterBy('type', 4).length >= 3) ? true : false);
	}

	toggleCommonWidget(widgetConstantHash) {
		let leaderboard = widgetConstantHash.findBy('type', 2);
		set(leaderboard, 'limitexceeded', this.isLimitExceededFor(leaderboard));

		let approval = widgetConstantHash.findBy('type', 10);
		set(approval, 'limitexceeded', this.isLimitExceededFor(approval));

		if (this.isDefaultDashboard) {
			let achievements = widgetConstantHash.findBy('type', 3);
			set(achievements, 'limitexceeded', this.isLimitExceededFor(achievements));
		}
	}

	isLimitExceededFor(widget) {
		if(this.isWorkspaceFieldAvailableFor(widget)) {
			return this.widgetsVsAvailableWorkspaceIds[widget.type]?.length === 0;
		}
		return this.args.widgets.some(w => w.type === widget.type);
	}

	isWorkspaceFieldAvailableFor(widget) {
		return this.currentAccount.isMultiWorkspaceMode && [WIDGET_TYPES.leaderBoard, WIDGET_TYPES.achievements].includes(widget.type);
	}

	// Live widgets are score-card, bar-chart, donut-chart
	get liveWidgetsCount() {
		let widgets = this.args.widgets;
		return (widgets.filterBy('type', 0).length + widgets.filterBy('type', 1).length + widgets.filterBy('type', 5).length);
	}

	// Ticket analytics widgets are Ticket-sla-card, Avg-resolution-chart, Avg-response-chart
	get ticketAnalyticsWidgetsCount() {
		let widgets = this.args.widgets;
		return (widgets.filterBy('type', 7).length + widgets.filterBy('type', 8).length + widgets.filterBy('type', 9).length);
	}

	constructor() {
		super(...arguments);

		if((!this.currentUser.hasAbilities(['manage_team_dashboards'], GLOBAL_WORKSPACE_DISPLAY_ID)) || !this.canManageTeamDashboard){
			this.visibilityOptions.splice(1,1);
		}

	}

	@action
	getWidgetAriaLabel(widget) {
		if(widget.limitexceeded) {
			if(this.isWorkspaceFieldAvailableFor(widget)) {
				return this.intl.t(widget.limitexceededWSContent);
			}
 			return this.intl.t(widget.limitexceededContent, {totalCount : this.liveWidgetsMaxCount});
		} else {
			return this.intl.t(widget.ariaLabel);
		}
	}

	@action
	getAgentGroups() {
		const allWorkspaceIds = this.currentUser.getPrivilegedWorkspaces('manage_team_dashboards', this.includeGlobalWorkspaceInPrivilegedWorkspaces).map(workspace => workspace.id);
		let groups = this.store.peekAll('group')
		let agentGroups = groups.filter((group) => {
			if(this.currentAccount?.isMultiWorkspaceMode){
				// IN TEAM DASHBOARD SHOW ONLY THOSE WORKSPACE SPECIFIC GROUPS
				// WHERE AGENT HAS MANAGE TEAM DASHBOARD IN RESPECTIVE WORKSPACES
				return group.agentIds.includes(this.currentUser.userId) && allWorkspaceIds.includes(group.workspaceId + '');
			} else {
				return group.agentIds.includes(this.currentUser.userId);
			}
		});

		agentGroups.forEach(grp => {
			grp.id = grp.id.toString();
			grp.name = unescapeHtml(grp.name);
		});
		return agentGroups;
	}

	@action
	getAgentWorkspaces() {
		let isBusinessAgent = this.currentUser.isBusinessAgent;
		const allWorkspaceIds = this.workspaces.getCurrentUserWorkspaces(false).map(workspace => workspace.id);
		// manage_team_dashboards returns ALL WORKSPACES IN WHICH AGENT HAS REQUIRED PRIVILEGE
		// FILTERING ALL THE WORKSPACES THE AGENT IS NOT PART OF

		let agentWorkspaces = this.currentUser.getPrivilegedWorkspaces('manage_team_dashboards').filter(function(item){
			if(isBusinessAgent) {
				return allWorkspaceIds.includes(item.id) && !isITWorkspaceType(item);
			} else {
				return allWorkspaceIds.includes(item.id);
			}
		});
		return agentWorkspaces;
	}

	// Accessibility Focus Management
	focusName() {
		let firstElement = document.querySelector('input[name="dashboard[name]"]');
		firstElement && firstElement.focus();
	}

	@action
	didChange(elem) {
		elem.focus();
	}
}

import { DEFAULT_WIDGET_GRID_OPTIONS } from 'freshservice/constants/dashboard/grid-options';
import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action, computed } from '@ember/object';
import autoImportGridstack from 'freshservice/utils/dynamic-auto-imports/gridstack';
import { VISIBILITY_OPTIONS, VISIBILITY_VALUE } from 'freshservice/constants/dashboard/fields';
import translatePaths from 'freshservice/utils/translate-path-value';

export default class DashboardWidgets extends Component {
	gridOptions = DEFAULT_WIDGET_GRID_OPTIONS;
	visibilityValues = VISIBILITY_VALUE;
	allWorkspaces = this.workspaces.activeWorkspaces || [];

	@service store;
	@service flashMessages;
	@service dashboard;
	@service currentUser;
	@service currentAccount;
	@service dateTimeFormats;
	@service intl;
	@service agentsGroups;
	@service workspaces;

	@tracked isGridstackImported = false;
	@tracked dashboardList = null;
	@tracked isActivityOpen = false;
	@tracked isSampleDashboard = !this.currentUser.hasDefaultDashboard;
	@tracked workspaceModelData = null;

	get currentDashboard() {
		return this.args.dashboard;
	}

	// Sorting the widgets to match the view order (For proper keyboard navigation)
	get currentDashboardWidgets() {
		return this.dashboard.reorderWidgetsInVisibleOrder(this.args.dashboard.widgets);
	}

	get widgetFeatureAvailability() {
		let widgets = this.currentDashboard.widgets;
		return ((['leaderboard', 'achievement'].some((widget) => widgets.getEach('typeName').includes(widget))
		&& !this.dashboard.gamificationFeature) ||
		(["avg_first_response", "avg_resolution", "sla"].some((widget) => widgets.getEach('typeName').includes(widget))
		&& !this.dashboard.freshvisualsFeature));
	}

	get dateFormat() {
		return this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
	}

	get userName() {
		return this.currentDashboard.updatedBy.get('name');
	}

	get visibleLabelKey() {
		if(this.currentDashboard.visibility === VISIBILITY_VALUE.GROUP){
			return 'group_label';
		}
		else if(this.currentDashboard.visibility === VISIBILITY_VALUE.WORKSPACE){
		return 'workspace_label';
		}
		else{
			return 'label';
		}
	}

	get canShowDashboardHeader() {
		return (!this.loadDashboardList.isRunning && this.currentDashboard) || !this.currentAccount.hasFeature('team_dashboard');
	}

	@computed('agentsGroups.agentsGroupsUpdated')
	get visibleToValue() {
		let visibility = this.currentDashboard.visibility || this.visibilityValues.ONLY_ME;


		if(this.currentDashboard.visibility === VISIBILITY_VALUE.WORKSPACE) {
			this.workspaceModelData = this.workspaces.getWorkspaceObjectById(this.currentDashboard.workspace_id);
			return this.workspaceModelData.name;
		}

		if(this.currentDashboard.visibility !== this.visibilityValues.GROUP) {
			return VISIBILITY_OPTIONS.filter(opt => opt.id === visibility)[0].label;
		}

		if(!this.agentsGroups.isRunning) {
			return this.store.peekRecord('group', this.currentDashboard.group_id).name;
		}

		return null;
	}

	get isDefaultDashboard() {
		return (this.currentDashboard.isShared !== undefined) ? !this.currentDashboard.isShared : false;
	}

	constructor() {
		super(...arguments);

		if (this.isSampleDashboard) {
			this.currentUser.hasDefaultDashboard = true;
		}

		translatePaths(VISIBILITY_OPTIONS, this.intl);
		if(this.currentAccount.hasFeature('team_dashboard')) {
			this.loadDashboardList.perform();
		}
		this.importGridstack();
	}

	@(task(function* () {
		yield this.store.findAll('dashboard').then(dashboardList => {
				this.dashboardList = dashboardList;
			}).catch(() => {
				this.error = true;
				this.flashMessages.danger('failed to load dashboard list');
			});
	}).drop()) loadDashboardList;

	@action
	importGridstack() {
		if(!this.isGridstackImported) {
			autoImportGridstack().then((modules) => {
				window.gridstackInstance = modules[0];
				this.isGridstackImported = true
			});
		}
	}

	@action
	onDashboardChange() {
		this.currentDashboard = null;
		this.loadDashboard.perform();
	}

	@action
	openActivitiesModal() {
		this.isActivityOpen = true;
	}

	@action
	dismissSampleDashboardBanner() {
		this.isSampleDashboard = false;
	}

	willDestroy() {
    super.willDestroy(...arguments);
		window.gridstackInstance = null;
	}
}

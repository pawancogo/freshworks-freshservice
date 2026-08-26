import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { VISIBILITY_VALUE, MAX_DASHBOARD_COUNT } from 'freshservice/constants/dashboard/fields';

export default class ModuleDashboardHeaderComponent extends Component {
	@service router;
	@service currentUser;
	@service dashboard;
	@service fetch;
	@service flashMessages;
	@service intl;
	@service currentAccount;

	model = null;

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	@tracked
	deleteModalActive = false;

	get dashboardList() {
		return this.args.dashboardList;
	}

	get isDefaultDashboard() {
		return !this.args.model.isShared;
	}

	get defaultDashboard(){
		return this.dashboardList.filter((dashboard) => !dashboard.isShared)[0];
	}

	get teamDashboard() {
		return this.dashboardList.filter((dashboard) => dashboard.isShared);
	}

	get ownDashboard() {
		return this.teamDashboard.filter((dashboard) => dashboard.userId === this.currentUser.userId)
	}

	get dashboardRemainingCount() {
		return MAX_DASHBOARD_COUNT - this.ownDashboard.length;
	}

	get showBurgerMenu() {
		return this.currentAccount.hasFeature('team_dashboard');
	}

	get showNew() {
		return this.dashboard.canCreateDashboard();
	}

	get disableCreateDashboard() {
		return (this.dashboardRemainingCount === 0);
	}

	get showDelete() {
		return this.dashboard.canDeleteDashboard(this.args.model);
	}

	get showEdit() {
		return this.dashboard.canEditDashboard(this.args.model);
	}

	get showAsMenu() {
		return (this.showDelete || this.showNew);
	}

	@action
	showDeleteConfirm() {
		this.deleteModalActive = true;
	}

	@action
	deleteDashboard() {
		let dashboardName = this.args.model.name;
		this.deleteModalActive = false;
		this.args.model.deleteRecord();
		this.args.model.save().then(() => {
			this.flashMessages.success(this.intl.t('fs.dashboard.success.delete', {dashboard_name: dashboardName}));
			this.router.transitionTo('dashboard.show', 'default');
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.dashboard.errors.delete', {dashboard_name: dashboardName}));
		});
	}

	@action
	cloneDashboard() {
		let model = this.args.model;

		model.clone({
			name: `${this.intl.t('fs.common.copy_of')} ${model.name}`,
			visibility: { visibility: parseInt(VISIBILITY_VALUE.ONLY_ME) }
		}).then(data => {
			this.flashMessages.success(this.intl.t('fs.dashboard.success.clone', {dashboard_name: model.name}));
			this.router.transitionTo('dashboard.edit', data.dashboard.id);
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.dashboard.errors.clone', {dashboard_name: model.name}));
		});
	}
}

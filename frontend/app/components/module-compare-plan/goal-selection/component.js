import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { set, action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { MODULE_URLS } from 'freshservice/utils/common';
import { PLAN_GOALS } from 'freshservice/constants/admin/explore-plan';

export default class ModuleComparePlanGoalSelectionComponent extends Component {
	@service currentAccount;
	@service router;

	@reads('currentAccount.subscription.subscription_plan') currentPlan;
	planGoal = PLAN_GOALS
  dashboardUrl  = `/${MODULE_URLS.dashboard}`;
	nextPlanIndex = this.planGoal.findIndex(plan => plan.name === this.currentPlan.toLowerCase()) + 1;
	@tracked nextPlan = this.planGoal[this.nextPlanIndex].goal;
	@tracked activeGoal = this.nextPlan[0].name;

	get planExist(){
		return this.planGoal[this.nextPlanIndex] && this.currentAccount.isThpEnabled ? true : false
	}

	constructor() {
		super(...arguments);
		document.getElementById('default-header-wrapper')?.classList.add('empty-header-wrapper');
		document.getElementById('custom-header-wrapper')?.classList.remove('empty-header-wrapper');
	}

	@action
	chooseGoals(item) {
		if (item.class !== 'default')
			set(item, 'selected', !item.selected);
	}

	@action
	changeScreen(item) {
		this.activeGoal = item.name;
	}
	@action
	goToPlanComparison() {
		this.router.transitionTo('admin.explore-plan.plan-comparison');
	}

	willDestroy() {
		super.willDestroy(...arguments);
		if (window.location.pathname!=='/a/admin/explore-plan/plan-comparison') {
			document.getElementById('default-header-wrapper')?.classList.remove('empty-header-wrapper');
			document.getElementById('custom-header-wrapper')?.classList.add('empty-header-wrapper');
		}
	}

}

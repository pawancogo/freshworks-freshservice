import Component from '@glimmer/component';
import { equal } from 'macro-decorators';
import { set, action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { MODULE_URLS } from 'freshservice/utils/common';
import { PLAN_GOALS, PLAN_ID, TRIAL_STATUS, FEATURE_IMAGES } from 'freshservice/constants/admin/explore-plan';

export default class ModuleComparePlanPlanComparisonComponent extends Component {
	@service intl;
	@service currentAccount;
	@service currentUser;
  planGoal = PLAN_GOALS
  dashboardUrl  = `/${MODULE_URLS.dashboard}`;
  subscriptionUrl  = this.currentAccount.subscription.manage_subscription_url;
	currentPlan = this.currentAccount.subscription.subscription_plan.toLowerCase();
	currentPlanIndex = this.planGoal.findIndex(plan => plan.name === this.currentPlan);
	@tracked currentPlanGoals = this.planGoal[this.currentPlanIndex].goal ;
	@tracked nextPlan = this.planGoal[this.currentPlanIndex + 1 ] ;
	@tracked higherPlan = this.tryHigherPlans[0] ;
	@tracked previousPlan = this.currentPlan;
	@tracked previousPlanName;
	@tracked showAllFeatures = false
	@tracked emptyHigherPlan = false
	@tracked emptyCurrentPlan = this.currentPlanGoals.every(goal => goal.selected === false) ;
	@tracked activeTrial = false;
	@tracked terminateTrial = false;
	@tracked selectedPlanIndex;
	@tracked clickActivateButton = false;
	activeTrialPlan = this.currentAccount.subscription.trial_subscription_active;
	activeTrialPlanId = this.currentAccount.subscription.trial_subscription_plan;
	@tracked openFeature = false
	@tracked activeFeature;
	@tracked name;
	@tracked featureImages;
	@equal('currentAccount.subscription.skip_validation_type', null) skipValidationType;

	get planExist(){
		return this.planGoal[this.currentPlanIndex + 1] && this.currentAccount.isThpEnabled ? true : false
	}
	get tryHigherPlans(){
		return	this.planGoal.filter((plan , index) => index > this.currentPlanIndex )
	}

	get isCurretPlanPro(){
		return this.currentPlan == this.planGoal[2].name
	}

	get trialPlanStatus() {
		return this.activeTrialPlan === TRIAL_STATUS['active']
	}

	get checkCancelled(){
		return this.activeTrialPlan === TRIAL_STATUS['cancelled']
	}

	get checkExpired(){
			return this.activeTrialPlan === TRIAL_STATUS['expired']
	}

	get trialPlanName() {
			return PLAN_ID[this.activeTrialPlanId]
	}

	get trialPlanNameCap() {
			return this.intl.t("thp_plan.compare_plans.".concat(this.trialPlanName))
	}

	get featureName() {
			return this.intl.t("thp_plan.compare_plans.lowercase_goal."+ this.name)
	}

	constructor() {
		super(...arguments);
		document.getElementById('default-header-wrapper')?.classList.add('empty-header-wrapper');
		document.getElementById('custom-header-wrapper')?.classList.remove('empty-header-wrapper');
		if (this.planExist) {
			this.setSelectedChoice();
		}
	}

	setSelectedChoice() {
		set(this.currentPlanGoals[0],'selected',false)
		this.nextPlan.goal.forEach(nextGoal => {
			if (nextGoal.selected) {
				this.currentPlanGoals.forEach(currentGoal => {
					if (currentGoal.name == nextGoal.name) {
						set(currentGoal,'selected',true)
					}
				})
			}
		});
  }

	setEmptyFeature(){
		this.showAllFeatures = this.nextPlan.goal.every(goal => goal.selected === false);
		if (this.showAllFeatures=== false ) {
			this.emptyHigherPlan = this.higherPlan.goal.every(goal => goal.selected === false)
			this.emptyCurrentPlan = this.currentPlanGoals.every(goal => goal.selected === false) ;
		}
		else{
			this.emptyHigherPlan = false
			this.emptyCurrentPlan = false ;
		}
		this.name = this.nextPlan.goal.find(goal => goal.selected)?.name || this.name;
		this.previousPlanName = this.intl.t("thp_plan.compare_plans."+ this.previousPlan);
	}

	@action
  changeFeature(plan) {
		this.higherPlan = plan
		if (this.nextPlan.name !== this.higherPlan.name) {
			this.higherPlan.goal.forEach(item => set(item,'selected',false) )
			this.nextPlan.goal.forEach(goalNext =>  {
				if (goalNext.selected) {
					this.higherPlan.goal.forEach(goalHigher =>  {
						if (goalNext.name === goalHigher.name) {
							set(goalHigher,'selected',true)
						}
					})
				}
			})
		}
		this.previousPlan = this.planGoal[this.planGoal.findIndex(plan => plan.name === this.higherPlan.name) - 1].name;
		this.setEmptyFeature();
	}

	@action
	chooseGoals(goal) {
		set(goal, 'selected', !goal.selected);
		this.currentPlanGoals.forEach(item =>{
			if (item.name === goal.name) {
				set(item, 'selected', goal.selected);
			}
		})

		if (this.nextPlan.name !== this.higherPlan.name) {

			this.higherPlan.goal.forEach(item =>{
				if (item.name === goal.name) {
					set(item, 'selected', goal.selected);
				}
			})
		}
		this.setEmptyFeature();
	}
	@action
	toggleFeature(feature=null){
		this.openFeature = !this.openFeature;
		this.activeFeature = feature;
		this.featureImages = FEATURE_IMAGES[feature];
	}

	@action
	activateTrial(planName) {
			this.activeTrial = !this.activeTrial;
			this.selectedPlanIndex = PLAN_GOALS[PLAN_GOALS.findIndex(plan => plan.name === planName)].index;
			this.clickActivateButton = false;
	}

	@action
	terminatingTrial() {
			this.terminateTrial = !this.terminateTrial;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		if (window.location.pathname !== '/a/admin/explore-plan/goal-selection') {
			document.getElementById('default-header-wrapper')?.classList.remove('empty-header-wrapper');
			document.getElementById('custom-header-wrapper')?.classList.add('empty-header-wrapper');
		}
	}
}

import Component from '@ember/component';
import { copy } from 'ember-copy';
import { equal } from 'macro-decorators';
import { tracked } from '@glimmer/tracking';
import { action, set } from "@ember/object";
import { reads } from '@ember/object/computed';
import { inject as service } from '@ember/service';
import { PLAN_GOALS, GOAL_FILTER, PLAN_ID, PLAN_NAMES_ID, TRIAL_STATUS } from 'freshservice/constants/admin/explore-plan';

export default class ComparePlansComponent extends Component {
		@service intl;
		@service currentAccount;
		@reads('currentAccount.subscription.subscription_plan') subscriptionPlanName;
		@tracked filterGoals = GOAL_FILTER;
		@tracked activePlan = PLAN_NAMES_ID[this.subscriptionPlanName];
		@tracked currentPlans = copy(PLAN_GOALS , true);
		@tracked showAllFeatures ;
		@tracked isShowingModal = false;
		@tracked checkPlan = this.currentPlans.findIndex(plan => plan.name === this.activePlan);
		@tracked nextPlan = this.checkPlan + 1;
		@tracked activeTrial = false;
		@tracked tryActivatePlan;
		@tracked selectedPlanIndex;
		@tracked clickActivateButton = false;
		@tracked highlightFlag;
		activeTrialPlan = this.currentAccount.subscription.trial_subscription_active;
		activeTrialPlanId = this.currentAccount.subscription.trial_subscription_plan;
		@tracked emptyPlan = [];
		@tracked previousPlanName;
		@equal('currentAccount.subscription.skip_validation_type', null) skipValidationType;

	// reason for 3. 3 is the index of plans where enterprise is at index 3. and we dont want to show this button for enterprise
		get isThpEnabled(){
			return this.currentAccount.isThpEnabled && this.checkPlan !== 3 ? true : false;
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

		get isFirstPlanEmpty(){
			return this.emptyPlan.includes(this.currentPlans[0].name)
		}

		@action
		compareScreen() {
				this.isShowingModal = !this.isShowingModal;
				this.showAllFeatures = true;
				this.filterGoals.forEach(feature => set(feature,'selected',false));
				this.currentPlans.forEach(item => item.goal.forEach(goal => set(goal,'selected',false)));
				if(this.trialPlanStatus) {
						this.highlightFlag = this.trialPlanName;
				}
				else {
						this.highlightFlag = PLAN_GOALS[this.nextPlan].name;
				}
		}

		@action
		selectionFilter(filter) {
			this.emptyPlan = []
			let previousindex ;
				let flag = true;
				this.currentPlans.forEach(item => item.goal.forEach(goal =>{
						if(goal.name === filter.name){
								set(goal,'selected',!filter.selected)
						}
						if(goal.selected){
								flag=false
						}
				}));
				set(filter, 'selected', !filter.selected);
				this.showAllFeatures = flag;
				this.currentPlans.forEach((item, index) => {
					if (item.goal.every(goal => goal.selected === false) && !this.showAllFeatures) {
						this.emptyPlan.push(item.name)
						previousindex = index - 1
					}
				});
				if (previousindex) {
					this.previousPlanName =this.currentPlans[previousindex].name
				}
		}

		@action
		activateTrial(planName) {
				this.activeTrial = !this.activeTrial;
				this.selectedPlanIndex = PLAN_GOALS[PLAN_GOALS.findIndex(plan => plan.name === planName)].index;
				this.tryActivatePlan = this.intl.t("thp_plan.compare_plans.".concat(planName));
				this.clickActivateButton = false;
		}
}

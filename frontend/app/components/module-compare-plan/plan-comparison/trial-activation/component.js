import Component from '@ember/component';
import { action } from "@ember/object";
import { tracked } from '@glimmer/tracking';
import { reads } from '@ember/object/computed';
import { inject as service } from '@ember/service';
import { PLAN_GOALS, PLAN_NAMES_ID } from 'freshservice/constants/admin/explore-plan';

export default class TrialActivationComponent extends Component {
		
		@service trialActivation;
		@reads('currentAccount.subscription.subscription_plan') subscriptionPlanName;
		@tracked activePlan = PLAN_NAMES_ID[this.subscriptionPlanName];
		@tracked currentPlanIndex = PLAN_GOALS.findIndex(plan => plan.name === this.activePlan);
		@tracked clickActivateButton = false;
		allPlans = PLAN_GOALS;

		@action
		toggleAction() {
				this.clickActivateButton = !this.clickActivateButton;
		}

		@action
		showMessage() {
				this.trialActivation.trialToActivate(this.tryActivatePlan);
				if(this.screenMethodFlag) {
						this.screenMethod();
				}
				this.activateTrial(PLAN_NAMES_ID[this.tryActivatePlan]);
		}
}

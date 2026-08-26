import CurrentAccount from 'freshservice/services/current-account';
import { NON_TIME_TRACKING_PLANS } from 'freshservice/constants/common/time-entries';

export default class MSPcurrentAccount extends CurrentAccount {

	get hasTimeTrackingFeature() {
		let currentPlan = this.subscription.subscription_plan;
		const blockedPlans = NON_TIME_TRACKING_PLANS.filter(
			(plan) => plan !== 'Starter'
		);
		return !blockedPlans.includes(currentPlan);
	}
}

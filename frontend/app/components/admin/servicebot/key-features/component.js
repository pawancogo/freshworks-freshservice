import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
export default class ServicebotKeyFeaturesComponent extends Component {
	@service currentAccount;

	subscribedPlanIndex = this.args.appPlanOrder?.indexOf(this.subscribedPlan);

	get subscribedPlan(){
		return this.currentAccount.subscription.subscription_plan;
	}

	get plansToRender(){
		return this.currentAccount.isEsmCloudType ?
			[this.args.appPlanOrder[this.subscribedPlanIndex]] : this.args.appPlanOrder?.slice(this.subscribedPlanIndex);
	}

	get isMaxPlanSubscribed(){
		return this.currentAccount.isEsmCloudType ? true : this.subscribedPlanIndex === this.args.appPlanOrder?.length-1;
	}

}

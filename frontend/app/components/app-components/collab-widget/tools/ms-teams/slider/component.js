import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { APP_LIST } from 'freshservice/constants/collaboration';
import { inject as service } from '@ember/service';

export default class MsTeamsSlider extends Component {
	@tracked expandedChannel = "existingChannelCollab";
	@tracked isLoading;
	@tracked appDetails;

	constructor() {
		super(...arguments);
		this.appDetails = APP_LIST.find(app => app.key === this.args.channel);
	}

	@service currentAccount;

	get hasProPlan() {
		return ['Pro', 'Enterprise'].includes(this.currentAccount.subscription.subscription_plan);
	}

	@action collabTypeExpand(collabType) {
		if (collabType === this.expandedChannel) {
			this.expandedChannel = null;
		} else {
			this.expandedChannel = collabType;
		}
	}

	@action showLoader(loading) {
		this.isLoading = loading;
	}
}

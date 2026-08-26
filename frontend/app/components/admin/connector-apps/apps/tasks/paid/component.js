import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class AdminConnectorAppsAppsTasksPaidComponent extends Component {

	@service currentAccount;
	@service currentUser;

	@tracked canShowTaskModal = false;

	get subscriptionUrl() {
		return this.currentAccount.subscription.manage_subscription_url;
	}

	get availableTasks() {
		const taskUsage = this.args.taskUsageDetails.taskUsage;
		const remainingTasks = taskUsage.task_limit - taskUsage.task_count;
		return remainingTasks < 0 ? 0 : remainingTasks;
	}

}

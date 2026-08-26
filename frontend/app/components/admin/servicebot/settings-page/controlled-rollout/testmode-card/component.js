import { getOwner } from '@ember/application';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import Component from '@glimmer/component';
import { task } from 'ember-concurrency';

/** Inside config card "virtual_agent", if test mode (controlled rollout) is on, show the 3 cards handled below */
export default class TestmodeCardSection extends Component {
	@service fetch;
	@service router;
	@service flashMessages;
	@service intl;
	@service currentAccount;

	/** Inputs */
	appName = this.args.appName;

	/** Post API to set testing_mode false & reload the page on click of "Launch to everyone" */
	@task(function* () {
		const UPDATE_CONFIG_URL = `${this.appName}`;
		const request = {
			method: 'PUT',
			body: { configs: { testing_mode: false } },
		};
		const errorMsg = this.intl.t('fs.errors.something_went_wrong');

		if (this.args.workspaceId) {
			request.body.workspace_id = this.args.workspaceId;
		}

		yield this.fetch
			.request(UPDATE_CONFIG_URL, request)
			.then(() => {
				let successMsg;
				const workspaceName = this.args.workspaceName || '';
				if (workspaceName) {
					successMsg = this.intl.t(
						'fs.servicebot.controlled_rollout.launchall.testmode_success_msg_workspace',
						{ workspaceName }
					);
				} else {
					successMsg = this.intl.t(
						'fs.servicebot.controlled_rollout.launchall.testmode_success_msg'
					);
				}

				this.flashMessages.success(successMsg);
				this.args.onLaunchToEveryone?.();
			})
			.catch((error) => this.flashMessages.danger(error.message || errorMsg));
	})
	setTestModeFalse;

	@action
	launchToEveryone() {
		this.setTestModeFalse.perform();
	}
}

import { action } from '@ember/object';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { APP_TYPE as GCHAT_APP_TYPE } from 'freshservice/constants/admin/servicebot/gchat';

export default class TestPeriodAlertComponent extends Component {
	@service intl;

	/** Translations  */
	tKeyBase = 'fs.servicebot.controlled_rollout.launchall';
	tKeys = {
		middleMsg: `${this.tKeyBase}.${
			this.args.testModeUsers.length ? 'testmode_middle_msg' : 'middle_msg'
		}`,
		launch: `${this.tKeyBase}.launch`,
		inTestingPeriod: `${this.tKeyBase}.in_testing_period`,
		launchNow: 'fs.servicebot.controlled_rollout.user_channel_config.launch_now'
	};
	tTexts = {
		launchConfirmationMsg: this.args.appName === GCHAT_APP_TYPE
			? this.intl.t('fs.gchat.controlled_rollout.launch_confirmation_msg')
			: this.args.workspaceName
				? this.intl.t(`${this.tKeyBase}.launch_confirmation_msg_workspaces`, {
						workspaceName: this.args.workspaceName
				  })
				: this.intl.t(`${this.tKeyBase}.launch_confirmation_msg`)
	};

	@tracked showLaunchConfirmationModal = false;

	@action
	confirmLaunchToEveryone() {
		this.showLaunchConfirmationModal = true;
	}

	@action
	launchToEveryone() {
		this.showLaunchConfirmationModal = false;
		this.args.launchToEveryone?.();
	}
}

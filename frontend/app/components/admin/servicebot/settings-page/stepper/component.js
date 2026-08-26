import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { SLACK_SETUP } from 'freshservice/constants/admin/servicebot/slack';

export default class StepperComponent extends Component {
	@service intl;
	@service currentAccount;

	NOTIFICATION_STEP = SLACK_SETUP.NOTIFICATION_STEP;
	CHANNEL_STEP = SLACK_SETUP.CHANNEL_STEP;
	virtualAgent = this.intl.t(
		`fs.servicebot.${
			this.currentAccount.hasTempFeature('mee_legacy_va_migrate')
				? 'freddy_ai_agent'
				: 'virtual_agent'
		}`
	);

	@tracked currentStep = this.NOTIFICATION_STEP;
	isMspMode = this.currentAccount.hasFeature('msp_plugin');

	get isNotificationStepActive() {
		return this.currentStep === this.NOTIFICATION_STEP;
	}

	get isNotificationStepCompleted() {
		return this.currentStep > this.NOTIFICATION_STEP;
	}

	get notificationStepClass() {
		if (this.isNotificationStepActive) {
			return 'active-step';
		} else if (this.isNotificationStepCompleted) {
			return 'completed-step';
		}
		return '';
	}

	get isChannelStepActive() {
		return this.currentStep === this.CHANNEL_STEP;
	}

	get channelStepClass() {
		return this.isChannelStepActive ? 'active-step' : '';
	}

	get isLastStep() {
		return this.currentStep === this.CHANNEL_STEP;
	}

	get callbackForNotificationStep() {
		return this.showOnlyNotificationStep
			? this.args.toggleStepperModal
			: this.nextStep;
	}

	/**
	 * TODO: If slack workspaces enabled, feature_configs will be inside each workspace.
	 * When this modal is opened from within a workspace, need to handle config of that workspace below
	 */
	get isVirtualAgentEnabled() {
		const vaConfig = this.args.model?.feature_configs?.find(
			(config) => config.name === 'virtual_agent'
		);
		return vaConfig?.configs.virtual_agent;
	}

	get showOnlyNotificationStep() {
		/**
		 * 	- Should be a MSP account, 
		 *	- Should not 
				- be an enterprise plan, 
		 		- Should not have VA 
		 		- have neither Multiturn support nor VA summarized 
		**/
		const hasVAFeatures =
			this.currentAccount.hasVaSummarizeEnabled &&
			this.currentAccount.isMultiturnSupportInSlackChannel;
		return (
			!this.args.isEnterprise ||
			this.isMspMode ||
			!this.isVirtualAgentEnabled ||
			!hasVAFeatures
		);
	}

	@action
	nextStep() {
		if (!this.isLastStep) {
			this.currentStep++;
		}
	}
}

import FreddyConfigState from 'freshservice/Class/freddy/config-state';
import { VIRTUAL_AGENT_ROUTE } from 'freshservice/constants/admin/freddy-configs';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import {
	formatChannelLabels,
	getPartialAiAgentDeployment,
	isAgentDeployedOnAllChannels,
	isGchatEnabled
} from 'freshservice/utils/freddy-configs/conversational-support-checks';

const VA_SUMMARIZE_CONFIG_NAME = 'va_summarize';

export default class FreddyConfigsConversationalSupportComponent extends FreddyConfigState {
	@service intl;
	@service currentAccount;

	@tracked configToggleState;

	virtualAgentUrl = VIRTUAL_AGENT_ROUTE;
	virtualAgent = this.intl.t(`fs.servicebot.${this.currentAccount.hasTempFeature('mee_legacy_va_migrate') ? 'freddy_ai_agent' : 'virtual_agent'}`);

	constructor(owner, args) {
		super(owner, args);
		this.configToggleState = Boolean(this.isAccountAttrEnabled);
		this._onConfigToggle = this.onConfigToggle.bind(this);
		window.addEventListener('freddyConfigRolloutToggle', this._onConfigToggle);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		window.removeEventListener('freddyConfigRolloutToggle', this._onConfigToggle);
	}

	onConfigToggle(event) {
		if (event?.detail?.configName === VA_SUMMARIZE_CONFIG_NAME) {
			this.configToggleState = Boolean(event.detail.state);
		}
	}

	get isConversationalSupportToggledOn() {
		return Boolean(this.configToggleState);
	}

	get isVANotInstalled() {
		return !this.isSlackInstalled && !this.isMsTeamsInstalled && !this.isGchatInstalled;
	}

	get partialAiAgentDeployment() {
		return getPartialAiAgentDeployment(this.freddyConfigsData?.apiData, this.currentAccount);
	}

	get showAiAgentStudioConflictMessage() {
		if (!this.isConversationalSupportToggledOn || this.isVANotInstalled) {
			return false;
		}

		return isAgentDeployedOnAllChannels(this.freddyConfigsData?.apiData, this.currentAccount);
	}

	get showPartialAiAgentDeploymentMessage() {
		if (
			!this.isConversationalSupportToggledOn ||
			this.isVANotInstalled ||
			this.showAiAgentStudioConflictMessage
		) {
			return false;
		}

		return Boolean(this.partialAiAgentDeployment);
	}

	get aiAgentStudioConflictMessageKey() {
		return isGchatEnabled(this.currentAccount)
			? 'freddy_configs.ai_studio_channel_conflict'
			: 'freddy_configs.ai_studio_slack_teams_conflict';
	}

	get partialAiAgentDeploymentMessage() {
		const deployment = this.partialAiAgentDeployment;
		if (!deployment) {
			return '';
		}

		const { channelsWithStudioAgent, channelsWithClassicAgent } = deployment;
		const translate = (key, params) => this.intl.t(key, params);
		const messageKey = channelsWithStudioAgent.length === 1
			? 'freddy_configs.ai_studio_partial_deploy_has'
			: 'freddy_configs.ai_studio_partial_deploy_have';

		return this.intl.t(messageKey, {
			channelsWithClassicAgent: formatChannelLabels(channelsWithClassicAgent, translate),
			channelsWithStudioAgent: formatChannelLabels(channelsWithStudioAgent, translate)
		});
	}
}

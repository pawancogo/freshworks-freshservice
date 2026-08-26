import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
export default class MSTeamsAddChannels extends Component {
	@service currentAccount;

	apiData = this.args.model?.feature_configs?.find(
		(config) => config.name === 'virtual_agent'
	);
	@tracked optForAdvancedVA = this.apiData?.configs?.opt_for_advance_va;

	isLegacyVACustomer = this.apiData?.configs?.legacy_va_customer || false;

	constructor() {
		super(...arguments);
		const VAConfigElement = document.querySelector(
			'[data-test-id="virtual_agent-config-card"]'
		);
		if (VAConfigElement) {
			VAConfigElement.addEventListener(
				'updateChannelsButton',
				this.updateButtonState
			);
		}
	}

	@action
	updateButtonState(data) {
		this.optForAdvancedVA = data?.detail.state;
	}

	get appName() {
		return this.args.appName;
	}

	get addChannelComponentPath() {
		return this.appName === 'Slack'
			? 'admin/servicebot/slack/additional-configs/add-channels/add-channels-modal'
			: 'admin/servicebot/msteams/add-channels-modal';
	}

	get isDisabled() {
		const hasLegacyVAMigrated = this.currentAccount.hasTempFeature(
			'mee_legacy_va_migrate'
		);
		if (this.appName === 'Slack') {
			const isMultiturnSupportEnabled = this.currentAccount.isMultiturnSupportInSlackChannel;
		const isVaSummarizeEnabled = (hasLegacyVAMigrated && this.isLegacyVACustomer) ?
				this.optForAdvancedVA : 
				this.currentAccount.hasVaSummarizeEnabled;

			return !(isMultiturnSupportEnabled && isVaSummarizeEnabled);
		}
		const disableTeams = (hasLegacyVAMigrated && this.isLegacyVACustomer) ?
			!(this.args.model?.msteams_rsc_supported && this.optForAdvancedVA) :
			!this.args.model?.msteams_rsc_supported;
		return disableTeams;
	}
}

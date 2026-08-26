import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { NAME_FEATURE_MAP, STATIC_CONFIGS, DISABLED_STATE, ENABLED_STATE, ACCOUNT_ATTR } from 'freshservice/constants/admin/freddy-configs';
import {
	isAgentDeployedOnAllChannels,
	isStudioAgentDeployedOnSupportPortal
} from 'freshservice/utils/freddy-configs/conversational-support-checks';

export default class FreddyConfigState extends Component {
	@service currentAccount;
	@service('freddy-configs-data') freddyConfigsData;

	@tracked toggleState = this.isToggled


	get isToggled(){
		return this.isDeactivated ? false : Boolean(this.configState);
	}

	get configName(){
		return this.args.configName;
	}

	get configFeatureMapping(){
		return NAME_FEATURE_MAP[this.configName];
	}

	get isStaticEnabledState(){
		return this.configState === ENABLED_STATE;
	}

	get isStaticConfig(){
		return STATIC_CONFIGS.includes(this.configName);
	}

	get isDeactivated(){
		return this.configState === DISABLED_STATE;
	}

  get isSlackInstalled(){
		return this.currentAccount.installedApps.service_bot_slack;
	}

	get isMsTeamsInstalled(){
		return this.currentAccount.installedApps.msteams;
	}

	get isGchatInstalled(){
		return this.currentAccount.installedApps.service_bot_gchat;
	}

	get isConversationalSupportDeactivated(){
		return this.configName === 'va_summarize' && !this.isSlackInstalled && !this.isMsTeamsInstalled && !this.isGchatInstalled;
	}

	get isConversationalSupportAiAgentConflict(){
		return this.configName === 'va_summarize' &&
			isAgentDeployedOnAllChannels(this.freddyConfigsData?.apiData, this.currentAccount);
	}

	get isSupportPortalAiAgentConflict(){
		return this.configName === 'virtual_agent_portal' &&
			isStudioAgentDeployedOnSupportPortal(this.freddyConfigsData?.apiData);
	}

	get configState(){

		if(this.args.disabled || this.isConversationalSupportDeactivated || this.isConversationalSupportAiAgentConflict || this.isSupportPortalAiAgentConflict){
			return DISABLED_STATE;
		}

		if(this.isStaticConfig && this.isAccountAttrEnabled){
			return ENABLED_STATE;
		}

		/**
			*Static configs doesn't have tempFeature hence seperately handled.
		*/
		if(this.isStaticConfig || !this.isFeatureEnabled){
			return DISABLED_STATE;
		}

		return Boolean(this.isAccountAttrEnabled);
	}

	get isFeatureEnabled(){
		const configFeatureMapping = this.configFeatureMapping;

		if(!configFeatureMapping?.flag){
			return true;
		}

		if(configFeatureMapping?.flagType === ACCOUNT_ATTR){
			return this.currentAccount.accountData.freddy_configs[configFeatureMapping?.flag]
		}

		return this.currentAccount.hasTempFeature(configFeatureMapping?.flag)
	}

	get isAccountAttrEnabled(){
		return this.currentAccount.accountData.freddy_configs[this.configFeatureMapping?.accountAttrName];
	}
}

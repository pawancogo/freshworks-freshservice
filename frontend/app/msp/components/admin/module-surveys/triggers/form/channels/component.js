import ModuleTriggerFormChannelsComponent from 'freshservice/components/admin/module-surveys/triggers/form/channels/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { CHANNEL_TABS } from 'freshservice/constants/triggers/form';
import { APP_TYPE as SLACK_APP_TYPE } from 'freshservice/constants/admin/servicebot/slack';

export default class MspModuleTriggerFormChannelsComponent extends ModuleTriggerFormChannelsComponent {

	get excludeChannels() {
		return [SLACK_APP_TYPE, 'teams'];
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get filteredChannelTabs() {
		// Exclude channels MsTeams & Slacks for MSP
		return CHANNEL_TABS(this.currentAccount, this.args.triggerEditable).filter(tab => {
			return tab.visible && !this.excludeChannels.includes(tab.id);
		})
	}
}

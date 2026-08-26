import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { AUDIENCE_STRINGS, CHANNEL_STATE_MAP } from 'freshservice/constants/dashboard/announcement-widget';
import { get } from '@ember/object';

export default class NewAnnouncementChannelCardMainComponent extends Component {
	@service currentAccount;
	@service intl;

	get isVirtualAgent(){
		return this.args.propertyName ==='slack' || this.args.propertyName === 'msteams';
	}

	get isVAInstalled(){
		return this.isVirtualAgent && this.currentAccount.installedApps.service_bot_slack;
	}

	get vaNotInstalledMessage(){
		let appName = this.args.propertyName=== 'slack' ? 'slack': 'msteams';

		return this.intl.t(`fs.dashboard.announcements.multi_step_form.channel.${appName}_not_installed`)
	}

	get disableToggle(){
		return this.args.propertyName==='portal' && this.args.model.visibility === AUDIENCE_STRINGS.NONE;
	}

	get isNotInstalledVA(){
		return this.isVirtualAgent && !this.isVAInstalled;
	}

	get isToggled(){
		return !!get(this.args.model, CHANNEL_STATE_MAP[this.args.propertyName]);
	}

}

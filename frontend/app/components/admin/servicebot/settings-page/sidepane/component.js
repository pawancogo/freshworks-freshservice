import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import WorkspaceUtils from 'freshservice/utils/modules/servicebot/workspaces.utils';

export default class ServicebotSettingsPageSidepaneComponent extends Component {
	@service currentAccount;
	@service currentUser;
	@tracked showAnnouncementModal = false;
	multiWsEnabledWithData = WorkspaceUtils.multiWsEnabledWithData(this.currentAccount, this.args.model);

	get canShowAnnouncements() {
		const canCreateAnnouncement = this.currentUser.hasAbilities([
			'create_announcements',
		]);
		return (
			this.args.appConstants.sidePane?.announcement && canCreateAnnouncement
		);
	}

	get customizeAppLink() {
		if (this.args.appName === 'slack' || this.args.appName === 'gchat') {
			return this.args.model?.customize_url;
		}
		return this.args.appConstants.customizeAppLink;
	}

	get showLearnMore() {
		return this.args.appConstants?.appType === 'gchat';
	}

	get canShowExploreApps() {
		return (this.args.appConstants.sidePane?.exploreApps && this.currentAccount.virtualAgentEnabled);
	}

	@action
	toggleAnnouncementModal() {
		this.showAnnouncementModal = !this.showAnnouncementModal;
	}
}

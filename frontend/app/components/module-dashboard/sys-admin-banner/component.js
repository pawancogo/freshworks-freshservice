import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { trackInAnalytics } from 'freshservice/utils/common';
import { tracked } from '@glimmer/tracking';
import { storageFor } from 'ember-local-storage';
import injectScripts from 'freshservice/utils/inject-scripts';

export default class SysAdminBannerComponent extends Component {
	@storageFor('dashboard') dashboardLocalStorage;
	@service intl;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@tracked showSysAdminBanner;
	@tracked showVideoPlayer;
	@tracked showRemoveConfirmation = false;
	localStoreKey;

	constructor() {
		super(...arguments);
		this.localStoreKey = `${this.currentUser.userId}::${this.currentAccount.id}::isSysAdminBannerDismissed`;
		const isDismissed = JSON.parse(
			this.dashboardLocalStorage.get(this.localStoreKey) || false
		);
		this.showSysAdminBanner = this.currentUser.sysAdminBanner && !isDismissed;
	}

	@action
	removeSysAdminBanner() {
		this.dashboardLocalStorage.set(this.localStoreKey, JSON.stringify(true));
		this.showSysAdminBanner = false;
		trackInAnalytics({
			eventName: 'remove-sys-banner-button-clicks',
			options: {
				agent_id: this.currentUser.userId,
				account_id: this.currentAccount.id,
			},
		});
		this.showRemoveConfirmation = false;
	}

	@action
	handleWatchVideo() {
		this.showVideoPlayer = true;
	}

	@action
	closeBanner() {
		this.showRemoveConfirmation = true;
	}

	@action
	async loadWistiaScript() {
		try {
			await injectScripts({
				src: 'https://fast.wistia.com/player.js',
				id: 'wistia-player-js',
			});
		} catch (error) {
			this.flashMessages.warning(
				this.intl.t('fs.dashboard.banners.sys_admin.video_play_error_msg')
			);
			this.dashboardLocalStorage.set(this.localStoreKey, JSON.stringify(false));
		}
	}
}

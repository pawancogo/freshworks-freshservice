import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import {
	ADMIN_CONFIG_URL,
	MS_TEAMS_PATH,
	SLACK_PATH,
	SERVICEBOT_MS_TEAMS_PATH,
	LATEST_ZOOM_VERSION,
} from 'freshservice/constants/collaboration';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

export default class ConfiguredAppCardComponent extends Component {
	@service fetch;
	@service flashMessages;
	@service intl;
	@service currentAccount;
	@reads('args.app') app

	@tracked appEnabled = this.app.enabled;
	@tracked inProgress = false;
	@tracked showUninstallConfimation = false;
	@tracked canShowZoomReAuthenticateLink = false;
	viewAuthLink = SERVICEBOT_MS_TEAMS_PATH;

	constructor() {
		super(...arguments);
		if (this.app.isInstalledApp) {
			let installationStatus =
				this.currentAccount.installedApps?.[this.app.key]?.install_status;
			this.inProgress = installationStatus === 'in_progress';
			this.canShowZoomReAuthenticateLink =
				this.currentAccount.installedApps?.[this.app.key]?.app_version !==
					LATEST_ZOOM_VERSION && !this.inProgress;
		}
	}

	get viewConfigLink() {
		if(this.isMsTeamsApp){
			return MS_TEAMS_PATH;
		}
		else if(this.isSlackApp) {
			return SLACK_PATH;
		}
	}

	get hasProPlan() {
		return ['Pro', 'Enterprise'].includes(this.currentAccount.subscription.subscription_plan);
	}

	get currentVersion() {
		return Number(this.currentAccount.installedApps?.msteams?.version?.slice(1) || 0);
	}

	get upgradeAvailable() {
		if (this.isMsTeamsApp) {
			let minCollabSupportVersion = 3;
			let canUpgradeToV4 = this.currentVersion < 4 && this.hasProPlan;
			return this.currentVersion < minCollabSupportVersion || canUpgradeToV4;
		} else {
			return false;
		}
	}

	get isMsTeamsApp(){
		return this.args.app.key === 'ms_teams';
	}
	get isSlackApp(){
		return this.args.app.key === 'slack';
	}

	get isMsTeamsOrSlack() {
		return this.isMsTeamsApp || this.isSlackApp
	}

	@action
	uninstallApp() {
		this.fetch.request(`/integrations/${this.app.key}/uninstall`, {
			method: 'DELETE'
		}, true).then(()=>{
			this.args.onUninstallApp(this.app.key);
			let apps = this.currentAccount.installedApps;
			delete apps[this.app.key];
		}).catch(() =>{
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}).finally(() => {
			this.showUninstallConfimation = false;
		});
	}

	@action
	toggleShowUninstallConfimation() {
		this.showUninstallConfimation = !this.showUninstallConfimation;
	}

	@action
	toggleAppProperties() {
		this.appEnabled = !this.appEnabled;

		this.fetch
			.request(ADMIN_CONFIG_URL, {
				method: 'PUT',
				body: { [this.app.key]: { enabled: this.appEnabled}},
			})
			.then(() => {
				const msg = this.appEnabled ? 'fs.collaborate.app_enabled' : 'fs.collaborate.app_disabled';
				this.flashMessages.success(
					this.intl.t(msg, { app: this.app.title })
				);
			})
			.catch(() => {
				this.appEnabled = !this.appEnabled;
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}
}

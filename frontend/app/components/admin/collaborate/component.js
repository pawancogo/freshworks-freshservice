import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { APP_LIST, MS_TEAMS_INSTALL_LINK, SLACK_INSTALL_LINK } from 'freshservice/constants/collaboration';
import { MODULE_URLS } from 'freshservice/utils/common';
import { A } from '@ember/array';
import { action } from '@ember/object';
export default class AdminCollaborateComponent extends Component {
	@service currentAccount;

	@tracked activeApps = A([]);
	@tracked inactiveApps = A([]);

adminHomeUrl = `/${MODULE_URLS.admin_home}`;

@service currentAccount;
@service router;
@service flashMessages;
@service intl;

	constructor() {
		super(...arguments);
		this.groupAppByStatus();
		this.showInstallationProgess();
	}

	get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.collaborate.title"),
				testId: 'collaborate-title'
			}
		];
	}

	get learnMoreLink() {
		return "https://support.freshservice.com/en/support/solutions/articles/50000006016-collaborator"
	}


	groupAppByStatus() {
		APP_LIST
		.filter(app => app.showInAdminConfig && (!app.tempFeature || this.currentAccount.hasTempFeature(app.tempFeature)))
		.forEach(app => {
			let isAppActive;
			if (app.isInstalledApp) {
				isAppActive = this.currentAccount.installedApps?.[app.key]
			} else {
				isAppActive = this.args.model.config[app.key]?.installation_status
			}
			if (isAppActive) {
				this.activeApps.pushObject({ ...app, ...this.args.model.config[app.key] });
			} else {
				if(app.key==='ms_teams') {
					this.inactiveApps.pushObject({...app, installLink: MS_TEAMS_INSTALL_LINK});
				}
				else if(app.key==='slack') {
					this.inactiveApps.pushObject({...app, installLink: SLACK_INSTALL_LINK});
				}
				else{
					this.inactiveApps.pushObject(app);
				}
			}
		});
	}

	showInstallationProgess() {
		// this logic needs to be moved to api response in Phase 2
		const { installed_app, error_code } = this.router.currentRoute?.queryParams || {};
		if (installed_app) {
			const app = APP_LIST.find(app => app.key === installed_app);
			if(!app || app.hideNotification) return;

			if (!error_code) {
				this.flashMessages.success(
					this.intl.t('fs.collaborate.app_installation_in_progress', {
						app: app.fullTitle || app.title,
					})
				);
			} else {
				if (error_code === 'access_denied') {
					this.flashMessages.danger(
						this.intl.t('fs.collaborate.app_installation_failed', {
							app: app.fullTitle || app.title,
						})
					);
				}
			}
		}
	}

	@action
	onUninstallApp(appKey) {
		let channel = this.activeApps.find((app)=> app.key === appKey);
		this.inactiveApps.pushObject(channel);
		this.activeApps = this.activeApps.filter((app)=> app.key !== appKey);
	}
}

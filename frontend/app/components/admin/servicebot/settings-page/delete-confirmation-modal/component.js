import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class AdminServicebotSettingsPageDeleteConfirmationModalComponent extends Component {
	@service currentAccount;
	@service intl;

	get modalContent() {
		switch (this.deleteContext) {
			case 'gchat':
				return {
					title: this.intl.t('fs.gchat.uninstall_modal_title'),
					alertText: this.intl.t('fs.common.important'),
					descriptionText: this.intl.t('fs.gchat.uninstall_confirmation_msg'),
					submitText: this.intl.t('fs.common.uninstall')
				};
			case 'multiWorkspace':
				return {
					title: this.intl.t('fs.servicebot.workspaces.uninstall_x_app', { app: this.args.appName }),
					alertText: this.intl.t('fs.servicebot.workspaces.proceed_with_caution'),
					descriptionText: this.intl.t('fs.servicebot.workspaces.uninstall_description_text', {
						workspaceLength: this.args.workspaceLength
					}),
					submitText: this.intl.t('fs.common.uninstall')
				};
			case 'workspace':
				return {
					title: this.intl.t('fs.servicebot.workspaces.remove_x_workspace', { workspaceName: this.args.workspaceName }),
					alertText: this.intl.t('fs.servicebot.workspaces.proceed_with_caution'),
					descriptionText: this.intl.t('fs.servicebot.workspaces.delete_ws_description_text', {
						featuresLength: this.featuresLength
					}),
					descriptionFooter: this.intl.t(`fs.servicebot.workspaces.${this.deleteWSDescriptionFooterKey}`),
					confirmationMsg: this.intl.t('fs.servicebot.workspaces.delete_ws_confirmation_msg'),
					submitText: this.intl.t('fs.common.remove')
				};
			default:
				return {
					title: this.intl.t('fs.common.uninstall'),
					alertText: this.intl.t('fs.common.important'),
					descriptionText: this.intl.t('fs.msteams.uninstall_confirmation_msg'),
					submitText: this.intl.t('fs.common.uninstall')
				};
		}
	}

	get deleteContext() {
		if (this.args.isMultiSlackWorkspaceApplicable) {
			return this.args.workspaceId ? 'workspace' : 'multiWorkspace';
		}
		if (this.args.routeAppName === 'gchat') {
			return 'gchat';
		}
		return 'default';
	}

	/** Red “Important” strip: hidden for Slack multi-workspace flows and for Google Chat uninstall */
	get shouldShowImportantAlert() {
		if (this.args.isMultiSlackWorkspaceApplicable) {
			return false;
		}
		return this.args.routeAppName !== 'gchat';
	}

	get isRemoveWorkspace(){
		return this.deleteContext==='workspace';
	}

	get deleteWSDescriptionFooterKey(){
		return this.featuresLength ? 'delete_ws_description_footer' : 'delete_ws_no_enabled_feature_msg';
	}

	get featuresLength(){
		return this.args.featureTitles?.length;
	}
}

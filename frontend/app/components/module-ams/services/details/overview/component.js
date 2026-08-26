import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class AmsServicesDetailsOverviewComponent extends Component {

	@service router;
	@service intl;
	@service currentAccount;
	@service('alerts') alertsService;
	@service currentUser;
	@service('services') servicesService;

	get attachments() {
		return this.args.model.attachments.filter((file) => file.id);
	}
	get cloudFiles() {
		return this.args.model.cloudFiles.filter((file) => file.id);
	}

	get attachmentsCount() {
		return this.attachments.length + this.cloudFiles.length;
	}

	get queryParamsForService() {
		return {
			queryParams: {
				service_id: this.args.model?.id,
				ref_id: this.args.model?.assetRefId
			}
		};
	}

	get isAMSEnabledWs() {
		return this.currentAccount.hasWorkspaceFeature('alert_management');
	}

	get isWsSimilar() {
		return this.currentAccount.isSingleWsMode || (this.currentAccount.currentWorkspaceId === this.args.model.workspaceId);
	}

	get canConfigureAlertManagementWs() {
		return this.currentUser.hasAbility('configure_alert_management', this.workspaceId);
	}

	get canShowAddMonToolBannerNonWS() {
		return  (this.alertsService.canConfigureAMS || this.alertsService.canManageAlerts) && this.alertsService.isAMSEnabled;
	}

	get canShowAddMonToolBannerWS() {
		return (this.canConfigureAlertManagementWs
							&& this.isAMSEnabledWs
							&& (this.currentAccount.isSingleWsMode || this.currentAccount.currentWorkspaceId === this.args.model.workspaceId));
	}

	get canShowAddMonToolBanner() {
		const canShowAddTool = (this.servicesService.canScopeManageAsset(this.args.model) && this.args.model.hasIntegrations && !this.args.model.deleted && this.alertsService.canConfigureAms(this.workspaceId));
		return canShowAddTool && this.isAMSEnabledWs && this.isWsSimilar;
	}

	@action
	deleteAttachment(targetFile) {
		this.attachments.removeObject(targetFile);
	}

	@action
	deleteCloudFile(targetFile){
		this.cloudFiles.removeObject(targetFile);
		targetFile.deleteRecord();
	}

	@action
	goToSourceList() {
		document.querySelector('.tabs__item.alert-configurations').click();
	}

}

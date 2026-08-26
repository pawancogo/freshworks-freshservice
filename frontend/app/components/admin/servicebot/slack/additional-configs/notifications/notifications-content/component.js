import Component from '@glimmer/component';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import WorkspaceUtils from 'freshservice/utils/modules/servicebot/workspaces.utils';
import VASettingsUtils from 'freshservice/utils/modules/servicebot/settings-page.utils';
import { REQUESTER_NOTIFICATIONS, APPROVERS_NOTIFICATIONS } from 'freshservice/constants/admin/servicebot/slack';
import { BR_CONFIG_NAME } from 'freshservice/constants/admin/servicebot/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class AdminServicebotSlackNotificationsModalComponent extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;

	@tracked showError = false;
	@tracked configs = {};
	@tracked brConfigValue;

	requesterNotifications = REQUESTER_NOTIFICATIONS(this.intl);
	approverNotifications = APPROVERS_NOTIFICATIONS(this.intl);
	brConfigName = BR_CONFIG_NAME;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get notificationConfigUrl() {
		return 'slack';
	}

	get isSetupModal(){
		return this.args.isSetupModal;
	}

	get isSubmitDisabled(){
		return this.fetchNotificationConfigs.isRunning || this.saveNotifications.isRunning || this.showError;
	}

	get submitBtnText() {
	  return this.intl.t(`fs.common.${this.isSetupModal ? 'save_and_continue' : 'update'}`);
	}

	get workspaceId(){
		return this.args.workspaceId;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get showTriggersForApprovers() {
		return true;
	}
	
	@extendForMSP(EXTENSION_TYPE.PARENT)
	get showSimplifiedSlackFormOption() {
		return true;
	}

	constructor(){
		super(...arguments);
		this.constructConfigsFromModel();
	}

	constructConfigs(notificationConfigs, mandateBusinessRules){
		let configsArr = [...this.requesterNotifications, ...this.approverNotifications];

		this.configs = configsArr.reduce((acc, notification)=>{
			acc[notification.name] = Boolean(notificationConfigs[notification.name]);
			return acc;
		}, {});
		this.brConfigValue = Boolean(mandateBusinessRules);
	}

	updateConfigs(name, value){
		this.configs[name] = value;
	}

	async constructConfigsFromModel(){
		const modelData = await this.fetchNotificationConfigs.perform();
		if(!modelData) return;
		let notificationConfigs;
		let mandateBusinessRules;

		if(this.workspaceId && modelData.workspaces?.length){
			notificationConfigs = WorkspaceUtils.getVANotificationConfigs(modelData, this.workspaceId);
			mandateBusinessRules = WorkspaceUtils.getMandateBusinessRules(modelData, this.workspaceId);
		}
		else{
			notificationConfigs = VASettingsUtils.getVANotificationConfigs(modelData);
			mandateBusinessRules = VASettingsUtils.getMandateBusinessRules(modelData);
		}
		
		this.constructConfigs(notificationConfigs, mandateBusinessRules);
	}

	@action
	onNotificationChange(notification, event){
		this.updateConfigs(notification, event.target.checked);
	}

	@action
	async onSaveNotifications(){
		const res = await this.saveNotifications.perform();
		res && this.args.onSuccessCallback();
	}

	@action
	onBrConfigChange(value){
		this.brConfigValue = value;
	}

	@task(function*(){
		const res = yield this.fetch.request(this.notificationConfigUrl).catch(error=>{
			console.error(error, 'unable to get slack');
			this.showError = true;
		});

		if(res){
			return res;
		}
	}) fetchNotificationConfigs;

	@task(function*(){
		const reqBody = {
			configs: {
				notifications: this.configs,
				mandate_business_rules: this.brConfigValue
			}
		}

		if(this.workspaceId){
			reqBody.workspace_id = this.workspaceId;
		}

		const res = yield this.fetch.request('slack', {
			method: 'PUT',
			body: reqBody
		}).catch(error=>{
			console.error(error, 'unable to get update notifications');
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		if(res){
			this.flashMessages.success(this.intl.t("fs.msteams.notfications_changes_saved"));
			return res;
		}
	}).drop() saveNotifications;

}

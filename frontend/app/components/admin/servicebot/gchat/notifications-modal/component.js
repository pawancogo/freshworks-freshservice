import Component from '@glimmer/component';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import {
	GCHAT_AGENT_NOTIFICATIONS,
	GCHAT_REQUESTER_NOTIFICATIONS,
} from 'freshservice/constants/admin/servicebot/gchat';
import { BR_CONFIG_NAME } from 'freshservice/constants/admin/servicebot/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class AdminServicebotGchatNotificationsModalComponent extends Component {
  @service intl;
  @service fetch;
  @service flashMessages;

  @tracked showError = false;
  @tracked configs = {};

  modelData = null;

  @extendForMSP(EXTENSION_TYPE.PARENT)
  get agentNotifications() {
    return GCHAT_AGENT_NOTIFICATIONS(this.intl);
  }

  @extendForMSP(EXTENSION_TYPE.PARENT)
  get requesterNotifications() {
    return GCHAT_REQUESTER_NOTIFICATIONS(this.intl);
  }

  get showCancel() {
    return !this.isSetupModal;
  }
  brConfigName = BR_CONFIG_NAME;

  get isSetupModal(){
    return this.args.isSetupModal;
  }

  get isBrEnabled(){
    return Boolean(this.configs[this.brConfigName]);
  }

  get isSubmitDisabled(){
    return this.fetchNotificationConfigs.isRunning || this.saveNotifications.isRunning || this.showError;
  }

  get modalDirection(){
    return this.isSetupModal ? '' : 'right';
  }

  get modalTitle(){
    return !this.isSetupModal && this.intl.t('fs.servicebot.manage_settings')
  }

  get submitBtnText() {
    return this.intl.t(`fs.common.${this.isSetupModal ? 'save' : 'update'}`);
  }

  @extendForMSP(EXTENSION_TYPE.PARENT)
  get notificationConfigUrl() {
    return 'gchat';
  }
  @extendForMSP(EXTENSION_TYPE.PARENT)
  get hideBRToggle() {
    return false;
  }

  constructor(){
    super(...arguments);
    this.constructConfigsFromModel();
  }

  constructConfigs(vaConfigs) {
    const notificationConfigs = vaConfigs?.notifications ?? {};
    let configsArr = [...this.agentNotifications, ...this.requesterNotifications];

    if (!this.isSetupModal) {
      configsArr.push({ name: this.brConfigName });
    }

    this.configs = configsArr.reduce((acc, notification) => {
      const isBr = notification.name === this.brConfigName;
      acc[notification.name] = isBr
        ? Boolean(vaConfigs?.mandate_business_rules)
        : Boolean(notificationConfigs[notification.name]);
      return acc;
    }, {});
  }

  updateConfigs(name, value){
    this.configs = { ...this.configs, [name]: value };
  }

  async constructConfigsFromModel(){
    const modelData = await this.fetchNotificationConfigs.perform();
    this.modelData = modelData;
    const vaConfigs = modelData?.feature_configs
      ?.find(c => c.name === 'virtual_agent')
      ?.configs;
    if (!vaConfigs) {
      this.showError = true;
      return;
    }
    this.constructConfigs(vaConfigs);
  }

  @action
  onNotificationChange(notification, event){
    this.updateConfigs(notification, event.target.checked);
  }

  @action
  async onSaveNotifications(){
    const res = await this.saveNotifications.perform();
    if(res){
      this.args.toggleModal();
    }
  }

  @action
  onBrConfigChange(value){
    this.updateConfigs(this.brConfigName, value);
  }

  @task(function*(){
    const res = yield this.fetch.request(this.notificationConfigUrl).catch(error=>{
      console.error(error, 'unable to get gchat');
      this.showError = true;
    });

    if(res){
      return res;
    }
  }) fetchNotificationConfigs;

  @extendForMSP(EXTENSION_TYPE.PARENT)
  get requestBodyForUpdateNotifications() {
    const notificationsPayload = [...this.agentNotifications, ...this.requesterNotifications].reduce(
      (acc, { name }) => {
        acc[name] = Boolean(this.configs[name]);
        return acc;
      },
      {}
    );

    const body = {
      configs: {
        notifications: notificationsPayload,
      },
    };

    if (!this.isSetupModal) {
      body.configs.mandate_business_rules = Boolean(this.configs[this.brConfigName]);
    }

    return body;
  }

  @task(function*(){
    const res = yield this.fetch.request(this.notificationConfigUrl, {
      method: 'PUT',
      body: this.requestBodyForUpdateNotifications
    }).catch(error=>{
      console.error(error, 'unable to update notifications');
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });

    if(res){
      this.flashMessages.success(this.intl.t("fs.gchat.notifications_changes_saved"));
      return res;
    }
  }).drop() saveNotifications;
}


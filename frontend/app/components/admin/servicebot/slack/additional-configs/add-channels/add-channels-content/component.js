import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import WorkspaceUtils from 'freshservice/utils/modules/servicebot/workspaces.utils';
import VASettingsUtils from 'freshservice/utils/modules/servicebot/settings-page.utils';
export default class AdminMsteamsConfigCardComponent extends Component {
	@service intl;
	@service currentAccount;
	@service fetch;
	@service flashMessages;

	@tracked selectedList = [];
	@tracked channelList = [];
	@tracked selectedListIds = [];
	@tracked autoIncidentCreation;
	@tracked isDisabled = false;
	@tracked autoIncidentDisabled = true;
	channelsLimit = 10;
	virtualAgent = this.intl.t(`fs.servicebot.${this.currentAccount.hasTempFeature('mee_legacy_va_migrate') ? 'freddy_ai_agent' :'virtual_agent'}`);

	constructor() {
		super(...arguments);
		this.getAllChannels.perform();
	}

	// This getter is to filter the selected channels from available channels
	get getChannelsList() {
		return this.channelList.filter((channel) => !this.selectedListIds.includes(channel.channel_id));
	}

	get isMaxSelectionReached() {
		return this.selectedList.length >= this.channelsLimit;
	}

	get isSubmitDisabled(){
		return this.getAllChannels.isRunning || this.isDisabled;
	}

	get showAutoIncidentToggle() {
		return this.currentAccount.hasTempFeature('va_auto_incident_creation');
	}

	get translatedLabel() {
		if (this.args.isSetupModal) {
			return this.intl.t('fs.servicebot.select_channels');
		}
		return this.intl.t('fs.slack.features.add_channel_dropdown', {virtualAgent: this.virtualAgent});
	}

	get workspaceId(){
		return this.args.workspaceId;
	}

	@action
	onChannelSelect(value) {
		this.selectedList = value;
		this.selectedListIds = this.selectedList.map((item) => item.channel_id);
	}

	@action
	onAutoIncidentToggle(value) {
		this.autoIncidentCreation = value;
	}

	@action
	onSave() {
		this.addChannels.perform();
	}

	//This task is to get all the available channels and selected channels
	@(task(function* () {
		yield Promise.all([
			this.getAvailableChannels.perform(),
			this.getSelectedChannels.perform()
		]);
	}).restartable()) getAllChannels;

	//This task is to list all the available channels from the slack account
	@(task(function* () {
		let slackGroupsUrl = 'servicebot/slack-groups';
		let queryParams = new URLSearchParams({act_as: 'user'})
		if(this.workspaceId){
			queryParams.append('workspace_id', this.workspaceId);
		}
		
		slackGroupsUrl+=`?${queryParams.toString()}`;

		yield this.fetch.request(slackGroupsUrl).then((channels) => {
			this.channelList = channels.slack_groups;
		})
	}).restartable()) getAvailableChannels;

	/*
	* This task is to list all the selected channels from the slack account
	* Also updating auto incident creation toggle value
	*/
	@(task(function* () {
		yield this.fetch.request('slack').then((modelData) => {

			if(this.workspaceId && modelData.workspaces?.length){
				this.selectedList = WorkspaceUtils.getVAWhitelistedGroups(modelData, this.workspaceId);
				this.autoIncidentCreation = WorkspaceUtils.getVAAutoIncidentCreation(modelData, this.workspaceId);
			}
			else{
				this.selectedList = VASettingsUtils.getVAWhitelistedGroups(modelData);
				this.autoIncidentCreation = VASettingsUtils.getVAAutoIncidentCreation(modelData);
			}

			this.selectedListIds = this.selectedList.map((item) => item.channel_id);

			//We have to enable the toggle only when the slack has saved whitelisted channel
			this.autoIncidentDisabled = !this.selectedList;
		})
	}).restartable()) getSelectedChannels;

	@(task(function* () {
		this.isDisabled = true;
		const selectedItemsId = this.selectedList.map((item) => {
			return item.id ? { id: item.id } : {channel_id: item.channel_id}
		});

		const payload = {
			configs: {
				whitelisted_groups: selectedItemsId,
				auto_incident_creation: this.autoIncidentCreation
			}
		}

		if(this.workspaceId){
			payload.workspace_id = this.workspaceId;
		}

		const result = yield this.fetch
			.request('slack', { method: 'PUT', body: payload })
			.then(() => {
				this.isDisabled = false;
				this.flashMessages.success(this.intl.t('fs.msteams.channels_updated_successfully'));
				this.args.toggleModal();
			})
			.catch((error) => {
				const errorMessage = this.intl.lookup(`fs.slack.errors.${error.code}`) ?? this.intl.t('fs.errors.something_went_wrong');
				this.flashMessages.danger(errorMessage);
			});
		return result;
	}).restartable()) addChannels;
}

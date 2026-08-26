import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { SELECT_CHANNELS_OPTIONS, MODAL_CONFIG } from 'freshservice/constants/admin/servicebot/test-groups';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { buildValidations, validator } from 'ember-cp-validations';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';

export default class UserChannelConfigModal extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;
	@tracked showteamErrorMessage = false;
	@tracked showChannelErrorMessage = false;
	@tracked isValidated = false;

	isTeams = this.args.appName === 'msteams';
	maxUsers = 20;

	appNameMapping = {
		msteams: 'msteams',
		slack: 'slack',
		gchat: 'gchat'
	}

	selectChannelsOptions = SELECT_CHANNELS_OPTIONS(this.intl, this.appNameMapping[this.args.appName]);
	@tracked selectedOption = 'yes';
	@tracked model;
	@tracked selectedUserId;
	@tracked selectedUsers = this.args.testModeUsers;
	@tracked modalTitle;
	@tracked submitButtonText;
	@tracked successMsg;
	@tracked isUserUpdated = false;

	showUserChannelConfigModal = this.args.showUserChannelConfigModal;

	showOnlyUsersSection = this.args.showOnlyUsers;

	showCreateChannelSection = this.args.showCreateChannel;

	showChannelsCard = this.showOnlyUsersSection && this.showCreateChannelSection;

	showOnlyChannelFields = !this.showOnlyUsersSection && this.showCreateChannelSection;

	workspaceName = this.args.workspaceName || '';

	//Alert shown for new addition and editing users of test mode users is different
	isFirstTimeUserAddition = !this.args.testModeUsers?.length;

	constructor() {
		super(...arguments);

		this.setModelValidations();
		this.setModalTexts();
	}

	setModelValidations() {
		const owner = getOwner(this);
		const Validations = buildValidations({
			selectedTeam: [
			validator('presence', {
				presence: true,
				message: this.intl.t('fs.validation.required'),
				disabled: !(this.isTeams && this.showCreateChannelSection)
			})
			],
			channelName: [
				validator('presence', {
					presence: true,
					message: this.intl.t('fs.validation.required'),
					disabled: !this.showCreateChannelSection,
				}),
				validator('format', {
					regex: this.isTeams ? /^(?!_)[a-zA-Z0-9-_]+$/ : /^[a-zA-Z0-9-_]+$/,
					disabled: !this.showCreateChannelSection,
					message: this.intl.t('fs.servicebot.controlled_rollout.user_channel_config.channel_name_validation_error')
				}),
				validator('length', {
					max: 80,
					message: this.intl.t('fs.servicebot.controlled_rollout.user_channel_config.channel_name_length_error')
				})
			]
		});

		const ValidatedModel = EmberObject.extend(Validations);
		this.model = ValidatedModel.create(owner.ownerInjection(), {
			selectedTeam: this.selectedTeam,
			channelName: this.channelName
		});
	}

	get modalContentStrings() {
		const baseKey = 'fs.servicebot.controlled_rollout.user_channel_config';
		if(this.showOnlyUsersSection && this.showCreateChannelSection) {
			MODAL_CONFIG.USERS_AND_CHANNELS.loadingMsg = this.workspaceName ? `${baseKey}.config_save_loader_title_workspaces` : `${baseKey}.config_save_loader_title`
			return MODAL_CONFIG.USERS_AND_CHANNELS;
		}
		else if(this.showOnlyUsersSection) {
			MODAL_CONFIG.ONLY_USERS.loadingMsg = this.workspaceName ? `${baseKey}.users_save_loader_title_workspaces` : `${baseKey}.users_save_loader_title`
			return MODAL_CONFIG.ONLY_USERS;
		}
		MODAL_CONFIG.ONLY_CHANNELS.loadingMsg = this.workspaceName ? `${baseKey}.channel_save_loader_title_workspaces` : `${baseKey}.channel_save_loader_title`
		return MODAL_CONFIG.ONLY_CHANNELS;
	}

	setModalTexts() {
		const config = this.modalContentStrings;
		// Use GChat-specific title when only channel fields are shown (Create space)
		let modalTitleKey = config.modalTitle;
		if (this.args.appName === 'gchat' && this.showOnlyChannelFields) {
			modalTitleKey = 'fs.gchat.controlled_rollout.channel.create_space';
		}
		this.modalTitle = this.intl.t(modalTitleKey);
		this.submitButtonText = this.intl.t(config.submitButtonText);
		this.successMsg =
			this.args.appName === 'gchat'
				? this.intl.t('fs.gchat.controlled_rollout.testing_period_begins')
				: this.intl.t(config.successMsg);
		this.loadingMsg = this.intl.t(config.loadingMsg, {workspaceName: this.workspaceName});
	}

	get userAdditionAlertMsg()	{
		const suffix = this.isTeams ? 'teams' : this.args.appName;
		return this.intl.t(`fs.servicebot.controlled_rollout.user_channel_config.users_addition_alert_msg_${suffix}`);
	}

	@action
	onToggleCardChange(option) {
		this.selectedOption = option.name;
		this.resetModel();
	}

	get validations() {
		return this.model.validations;
	}

	get workspaceId(){
		return this.args.workspaceId;
	}

	validateFields() {
		const { isInvalid, attrs } = this.validations;

		if (this.selectedOption === 'yes' && isInvalid && this.isValidated) {
			this.showteamErrorMessage = attrs.selectedTeam?.messages || '';
			this.showChannelErrorMessage = attrs.channelName?.messages || '';
			return;
		}

		this.showteamErrorMessage = '';
		this.showChannelErrorMessage = '';
	}

	get disableSubmit() {
		return (this.showOnlyUsersSection && !this.showCreateChannelSection) ?
			!this.isUserUpdated :
			!(this.selectedUsers?.length > 0);
	}

	@action
	showYieldComponent(option) {
		return option.showYieldComponent && this.selectedOption === option.name;
	}

	@action
	onTeamChange(newValue) {
		this.model.set('selectedTeam', newValue);
		this.validateFields();
	}

	@action
	onChangeChannelName(channelName) {
		this.model.set('channelName', channelName);
		this.validateFields();
	}

   // Reset the model values
	@action
	resetModel() {
		this.model.setProperties({
			selectedTeam: null,
			channelName: null,
		});
		this.showTeamErrorMessage = false;
		this.showChannelErrorMessage = false;
	}

	@action
	onCloseConfigModal() {
		this.resetModel();
		this.selectedUsers = this.args.testModeUsers;
		this.args.onCloseConfigModalAction?.();
	}

	@action
	onSelectedUsers(users) {
		this.selectedUsers = users;
		this.isUserUpdated = true;
	}

	@action
	onSubmitTestGroupForm() {
		this.isValidated = true;
		this.validateFields();
		const isUserFieldValid = this.showOnlyUsersSection ?
			(this.selectedUsers?.length !==0 && this.selectedUsers?.length <= this.maxUsers):
			true;

		if (isUserFieldValid && (this.selectedOption !== 'yes' || this.validations.isValid)) {
			this.submitAction.perform();
		}
	}

	@(task(function *(){
		this.selectedUserId = this.selectedUsers?.map(user => user.id);
		const reqBody = {
			configs:{
				testing_group: {
					channel_name : this.model.channelName?.toLowerCase(),
					users: this.selectedUserId,
					team_name: this.model.selectedTeam?.name,
					realm_team_id: this.model.selectedTeam?.realm_team_id,
					group_parent_id: this.model.selectedTeam?.group_parent_id
				}
			}
		};
		const appName = this.args.appName;

		if(this.workspaceId){
			reqBody.workspace_id = this.workspaceId;
		}

		yield this.fetch
		.request(appName, {method: 'PUT', body: reqBody})
		.then(() => {
			this.flashMessages.success(this.successMsg);
			this.args.onCloseConfigModalAction?.();
			getOwner(this).lookup(`route:admin.${this.args.appName}`).refresh();
		})
		.catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}).finally(() => {
			this.isValidated = false;
		});
	})).drop() submitAction;

}

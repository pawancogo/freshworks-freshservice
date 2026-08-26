import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { set, action } from '@ember/object';
import { validator, buildValidations } from 'ember-cp-validations';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';

function channelValidator(value, options, model) {
	let intl = options.currentContext.intl;
	let inputValue = value && value.toLowerCase();

	let hasRestrictedSymbols = /[,!@#$%^&*()+='";:/|{}[\]\\~<>?]/.test(inputValue); // Special character are not allowed
	let hasAlphaNumericCharacters  = inputValue.replace(/-|_|\.|\s/g,'')?.length // channel name has length when underscore and hyphen are removed
	if (hasRestrictedSymbols || !hasAlphaNumericCharacters) {
		return intl.t('fs.collaborate.collab_widget.teams.new_channel_name_error');
	}

	const existingChannel = model.channels.find(channel => {
			let channelName = channel.realm_channel_name?.toLowerCase();
			return channelName === inputValue
	});
	return existingChannel ? intl.t("collab_widget.channel_name_error") : true;
}

class FormScope {
	@tracked showErrorMessage = false;
	@tracked reapplyValidations = false;
}

export default class NewChannelCollab extends Component {

	@service flashMessages;
	@service collaboration;
	@service intl;
	@service store;

	@tracked newCollabFormModel;
	@tracked formScope = new FormScope();

	hintConfig = {
		privacy: 'app-components/collab-widget/tools/ms-teams/privacy-hint'
	}


	constructor() {
		super(...arguments);
		this.createFormModel();
	}

	createFormModel() {
		let validations = buildValidations({
			team: validator('presence', { presence: true }),
			realm_channel_name: { validators: [
				validator('presence', { presence: true, ignoreBlank: true }),
				validator(channelValidator, {
					currentContext: this,
					dependentKeys: ['model.channels']
				})
			]},
		})
		let formObject = {
			team: null,
			channel: null,
			channels: [],
			privacy: this.intl.t("collab_widget.channel_access")
		}
		this.newCollabFormModel = EmberObject
			.extend(formObject)
			.extend(validations)
			.create(getOwner(this).ownerInjection());
	}

	constructMessageRequest() {
		return {
			tool: "ms_teams",
			context: this.args.context,
			context_id: this.args.contextId,
			realm_channel_name: this.channel.realm_channel_name.trim(),
			realm_channel_id: this.channel.realm_channel_id,
			group_id: this.channel.id,
			realm_team_name: this.newCollabFormModel.team.realm_team_name,
			realm_team_id: this.newCollabFormModel.team.realm_team_id,
			group_parent_id: this.newCollabFormModel.team.group_parent_id,
			adaptive_card_template: "ticket_collaboration"
		}
	}

	constructChannelRequest() {
		return {
			realm_channel_name: this.newCollabFormModel.realm_channel_name.trim(),
			description: this.newCollabFormModel.description,
			realm_team_id: this.newCollabFormModel.team.realm_team_id,
			group_parent_id: this.newCollabFormModel.team.group_parent_id,
			tool: "ms_teams"
		}
	}

	reapplyValidations() {
		this.formScope.reapplyValidations = !this.formScope.reapplyValidations;
	}

	displayValidationErrors() {
		if (!this.formScope.showErrorMessage) {
			this.formScope.showErrorMessage = true;
		}
	}


	async loadChannelList() {
		return await this.collaboration.getGroups({
			tool: "ms_teams",
			group_parent_id: this.newCollabFormModel.team?.group_parent_id
		}).then((teams) => {
			return teams
		}).catch((err) => {
			this.flashMessages.danger(err);
		})
	}

	@action
	async postMessageInNewChannel() {
		try {
			this.displayValidationErrors();
			this.newCollabFormModel.validate();
			if (this.newCollabFormModel.validations.isValid && this.newCollabFormModel.team?.is_bot_present) {
				this.args.showSliderLoader(true);
				let channelDetails = this.constructChannelRequest();
				this.channel = await this.collaboration.createNewGroup(channelDetails, this.args.context);
				let messageDetails = this.constructMessageRequest();
				const newCollab = await this.collaboration.postMessage(messageDetails);
				this.args.closeModal();
				window.open(newCollab.realmChannelUrl);
			}
		} catch(err) {
			this.flashMessages.danger(err);
		} finally {
			this.args.showSliderLoader(false);
		}
	}

	@action
	async onTeamChange() {
		if(this.newCollabFormModel.team?.is_bot_present) {
			let channels = await this.loadChannelList();
			set(this, 'newCollabFormModel.channels', channels);
			this.reapplyValidations()
		}
	}
}

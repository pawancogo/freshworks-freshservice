import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { validator, buildValidations } from 'ember-cp-validations';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';

function channelValidator(value, options) {
	let intl = options.currentContext.intl;
	let inputValue = value && value.toLowerCase();

	let hasRestrictedSymbols = /[.,!@#$%^&*()+='";:/|{}[\]\s\\`~<>?]/.test(inputValue); // Special character are not allowed
	let hasAlphaNumericCharacters  = inputValue.replace(/-|_/g,'')?.length // channel name has length when underscore and hyphen are removed
	if (hasRestrictedSymbols || !hasAlphaNumericCharacters) {
		return intl.t('fs.collaborate.collab_widget.slack.new_channel_name_error');
	}

	return true;
}

class FormScope {
	@tracked showErrorMessage = false;
}

class SelectedUsers {
	@tracked selectedAppUsers = [];
	@tracked selectedAgentGroups = [];
}

export default class NewChannelCollab extends Component {
	@service flashMessages;
	@service slackCollaboration;
	@service intl;
	@service store;
	@service('agents-groups') agentsGroupsService;

	@tracked newCollabFormModel;

	@tracked formScope = new FormScope();
	@tracked selectedUsers = new SelectedUsers();

	constructor() {
		super(...arguments);
		this.createFormModel();
	}

	createFormModel() {
		let validations = buildValidations({
			realm_channel_name: {
				validators: [
					validator('presence', { presence: true, ignoreBlank: true }),
					validator('length', { min: 2 }),
					validator(channelValidator, {
						currentContext: this,
					}),
				],
			},
		});
		let formObject = { realm_channel_name: null };
		this.newCollabFormModel = EmberObject.extend(formObject)
			.extend(validations)
			.create(getOwner(this).ownerInjection());
	}

	displayValidationErrors() {
		if (!this.formScope.showErrorMessage) {
			this.formScope.showErrorMessage = true;
		}
	}

	@action
	async postMessageInNewChannel() {
		try {
			this.displayValidationErrors();
			this.newCollabFormModel.validate();
			if (this.newCollabFormModel.validations.isValid) {
				this.args.showSliderLoader(true);

				const channelName = this.newCollabFormModel.realm_channel_name?.toLowerCase();

				const channelDetails = {
					realm_channel_name: channelName,
					tool: 'slack',
					agent_ids: this.selectedUsers.selectedAgentGroups.flatMap(
						(agentGroup) => agentGroup.agentIds
					),
					agent_emails: this.selectedUsers.selectedAppUsers.map((user) => user.email)
				};

				const channel = await this.slackCollaboration.createChannel(
					channelDetails
				);

				const postMessageDetails = {
					tool: 'slack',
					context: this.args.context,
					context_id: this.args.contextId,
					group_id: channel.id,
					realm_channel_name: channelName,
					adaptive_card_template:
						this.args.ticketType === 'Service Request'
							? 'sr_ticket_collaboration'
							: 'incident_ticket_collaboration',
					type: 'PUBLIC',
				};

				const newCollab = await this.slackCollaboration.postMessage(
					postMessageDetails
				);
				this.args.closeModal();
				window.open(newCollab.realmThreadUrl);

				if (channel.failed?.length) {
					this.args.showFailedUsers(channel.failed);
				}
			}
		} catch (err) {
			this.flashMessages.danger(err);
		} finally {
			this.args.showSliderLoader(false);
		}
	}

	@action
	getSlackUsers(searchTerm) {
		return this.slackCollaboration.getSlackUsers(searchTerm);
	}
}

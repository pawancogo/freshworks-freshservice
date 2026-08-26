import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import RSVP from 'rsvp';
import { validator, buildValidations } from 'ember-cp-validations';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';
import { task } from 'ember-concurrency';
import { later } from '@ember/runloop';
export default class ExistingChannelCollab extends Component {
	@tracked newCollabFormModel;
	@tracked channels = [];
	@tracked formScope = {
		showErrorMessage: false
	};

	@service flashMessages;
	@service collaboration;
	@service intl;
	@service store;

	constructor() {
		super(...arguments);
		this.createFormModel()
	}

	createFormModel() {
		let validations = buildValidations({
			team: validator('presence', { presence: true }),
			channel: validator('presence', { presence: true }),
		})
		let formObject = { team: null, channel: null }
		this.newCollabFormModel = EmberObject
			.extend(formObject)
			.extend(validations)
			.create(getOwner(this).ownerInjection());
	}

	@action
	postMessage() {
		if (!this.formScope.showErrorMessage) {
			this.formScope = { showErrorMessage: true }
		}
		if (this.newCollabFormModel.validations.isValid && this.newCollabFormModel.team?.is_bot_present) {
			var threadExists = this.args.collabList.findBy('groupId', this.newCollabFormModel.channel.id);
			if(threadExists) {
				this.args.closeModal();
				window.open(threadExists.realmThreadUrl, '_blank', 'noopener');
			} else {
				this.args.showSliderLoader(true);

				const { realm_channel_name, realm_channel_id } = this.newCollabFormModel.channel;
				const { group_parent_id, realm_team_id, realm_team_name } = this.newCollabFormModel.team;

				let request = {
					tool: 'ms_teams',
					context: this.args.context,
					context_id: this.args.contextId,
					realm_channel_name,
					realm_channel_id,
					group_id: this.newCollabFormModel.channel.id,
					realm_team_name,
					realm_team_id,
					group_parent_id,
					adaptive_card_template: 'ticket_collaboration'
				};

				this.collaboration.postMessage(request).then(newCollab => {
					this.args.closeModal();
					window.open(newCollab.realmThreadUrl, '_blank', 'noopener');
				}).catch(err => {
					this.flashMessages.danger(err);
				}).finally(() => {
					this.args.showSliderLoader(false);
				})
			}
		}
	}

	@(task(function* () {
		this.channels = new RSVP.Promise((resolve, reject) => {
			this.collaboration.getGroups({
				tool: "ms_teams",
				group_parent_id: this.newCollabFormModel.team?.group_parent_id
			}).then(channels => {
				resolve(channels)
			}).catch(err => {
				this.flashMessages.danger(err);
				reject()
			})
		});
		yield this.channels
}).restartable()) loadChannelList;

	@action
	onTeamChange() {
		this.channels = [];
		set(this, 'newCollabFormModel.channel', null);
		if(this.newCollabFormModel.team?.is_bot_present) {
			// Using 'later' to rerender the template to show the loading without older options in power select component
			later(
				this,
				function () {
					this.loadChannelList.perform();
				},
				0
			);
		}
	}
}

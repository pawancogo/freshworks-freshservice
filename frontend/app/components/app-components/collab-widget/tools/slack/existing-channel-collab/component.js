import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { validator, buildValidations } from 'ember-cp-validations';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';

export default class ExistingChannelCollab extends Component {
	@tracked newCollabFormModel;
	@tracked channels = [];
	@tracked formScope = {
		showErrorMessage: false
	};

	@service flashMessages;
	@service intl;
	@service slackCollaboration;

	constructor() {
		super(...arguments);
		this.createFormModel();
		if (!this.args.isCollabLimitReached) this.loadChannelList.perform(); 
	}

	createFormModel() {
		let validations = buildValidations({
			channel: validator('presence', { presence: true }),
		})
		let formObject = { channel: null }
		this.newCollabFormModel = EmberObject
			.extend(formObject)
			.extend(validations)
			.create(getOwner(this).ownerInjection());
	}

	@(task(function* () {
		this.channels = new Promise((resolve, reject) => {
			this.slackCollaboration.getSlackChannels({
				tool: "slack",
			}).then(channels => {
				resolve(channels);
			}).catch(err => {
				this.flashMessages.danger(err);
				reject();
			})
		});
		yield this.channels
})) loadChannelList;

	@action
	postMessage() {
		if (!this.formScope.showErrorMessage) {
			this.formScope = { showErrorMessage: true }
		}
		if (this.newCollabFormModel.validations.isValid) {
			var threadExists = this.args.collabList.findBy('groupId', this.newCollabFormModel.channel.id);
			if(threadExists) {
				this.args.closeModal();
				window.open(threadExists.realmThreadUrl, '_blank', 'noopener');
			} else {
				this.args.showSliderLoader(true);

				const { realm_channel_name, realm_channel_id, id, is_bot_present, type } = this.newCollabFormModel.channel;

				const request = {
					tool: 'slack',
					context: this.args.context,
					context_id: this.args.contextId,
					group_id: id,
					realm_channel_name,
					realm_channel_id,
					adaptive_card_template: this.args.ticketType === 'Service Request' ? 'sr_ticket_collaboration' : 'incident_ticket_collaboration',
					channel_type: type
				};

				this.slackCollaboration.postMessage(request, is_bot_present).then(newCollab => {
					this.args.closeModal();
					window.open(newCollab.realmThreadUrl, '_blank', 'noopener');
				}).catch((err) => {
					this.flashMessages.danger(err);
				}).finally(() => {
					this.args.showSliderLoader(false);
				})
			}
		}
	}
}

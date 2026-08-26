import Component from '@glimmer/component';

export default class ModuleTriggerFormChannelSlackComponent extends Component {
	constructor() {
		super(...arguments);

		this.args.updateChannelLoadingState(true);
		this.args.updateLoadedChannelsList(this.args.channel.id);
	}

	get model() {
		return this.args.model;
	}

	get slackCollectorId() {
		const teamChannel = this.model.channels?.find(ch => ch.type === this.args.channel.channelId);
		return teamChannel?.id;
	}
}

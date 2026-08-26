import Component from '@glimmer/component';

export default class ModuleTriggerFormChannelTeamsCollectorComponent extends Component {
	constructor() {
		super(...arguments);

		this.args.updateChannelLoadingState(true);
		this.args.updateLoadedChannelsList(this.args.channel.id);
	}

	get model() {
		return this.args.model;
	}

	get teamCollectorId() {
		const teamChannel = this.model.channels?.find(ch => ch.type === this.args.channel.channelId);
		return teamChannel?.id;
	}
}

import Component from '@glimmer/component';

export default class ModuleTriggerFormEmailChannelComponent extends Component {
	constructor() {
		super(...arguments);

		this.args.updateChannelLoadingState(true);
		this.args.updateLoadedChannelsList(this.args.channel.id);
	}

	get model() {
		return this.args.model;
	}

	get emailCollectorId() {
		const emailChannel = this.model.channels?.find(ch => ch.type === this.args.channel.channelId);
		return emailChannel?.id;
	}
}

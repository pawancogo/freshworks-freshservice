import Component from '@glimmer/component';
import { action } from '@ember/object';

const MAX_PLACEHOLDER_LENGTH = 60;
export default class ModuleTriggerFormPortalChannelComponent extends Component {
	maxPlaceholderLength = MAX_PLACEHOLDER_LENGTH;
	placeholderInputDisabledState = this.args.triggerEditable ? '' : 'disabled';

	constructor() {
		super(...arguments);

		this.args.updateLoadedChannelsList(this.args.channel.id);
	}
	
	get portalChannelModel() {
		return this.args.portalChannelPlaceholders;
	}

	get contentPlaceholderCharacterCount() {
		return this.portalChannelModel.contentPlaceholder.length;
	}

	get isBtnPlaceholderInvalid() {
		return this.portalChannelModel.buttonTextPlaceholder.length <= 0;
	}

	get isContentPlaceholderInvalid() {
		return this.contentPlaceholderCharacterCount <= 0;
	}

	@action
	updatePortalChannelModel(property, event) {
		this.args.updatePortalChannelPlaceholders(property, event.target.value);
	}
}

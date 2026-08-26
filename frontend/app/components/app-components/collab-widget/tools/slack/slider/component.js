import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class MsTeamsSlider extends Component {
	@tracked expandedChannel = "existingChannelCollab";
	@tracked isLoading;

	@action collabTypeExpand(collabType) {
		if (collabType === this.expandedChannel) {
			this.expandedChannel = null;
		} else {
			this.expandedChannel = collabType;
		}
	}

	@action showLoader(loading) {
		this.isLoading = loading;
	}
}

import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class ViewPortals extends Component {
	@tracked showPortals = false;

	get linkIcon() {
		return this.showPortals ? 'chevron-up' : 'chevron-down';
	}

	@action
	togglePortals() {
		this.showPortals = !this.showPortals;
	}
}

import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
export default class UiAlertsComponent extends Component {
	
	@tracked isOpen = true;
	
	get showBanner() {
		return typeof this.args.isOpen === 'boolean' ? this.args.isOpen : this.isOpen;
	}
	
	@action
	onClose() {
		this.isOpen = !!this.args.onClose?.() || false;
	}
}

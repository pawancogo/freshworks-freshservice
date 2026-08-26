import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class NewAnnouncementChannelCardComponent extends Component {

	get channelIcon(){
		return this.args.title === 'email' ? 'mail-box' : this.args.title;
	}

	@action
	onToggle(value){
		this.args.onFieldChange(this.args.title, 'toggle', value);
	}

	get showMainLayout() {
		if (this.args.isNotInstalledVA) {
			return true;
		}
		return this.args.isToggled;
	}

}

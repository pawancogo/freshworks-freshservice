import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class AdminServicebotSubmoduleComponent extends Component {
	@tracked showAddChannelsModal = false;

	@action
	toggleAddChannelsModal(){
		this.showAddChannelsModal = !this.showAddChannelsModal;
	}
}
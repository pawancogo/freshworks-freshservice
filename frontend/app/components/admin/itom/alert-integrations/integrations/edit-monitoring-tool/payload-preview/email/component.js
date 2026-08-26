import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class AdminItomAlertIntegrationEmailEditPayloadPreview extends Component {
	@tracked isEditPayloadOpen = false;

	@action
	closeEditPayload() {
		this.isEditPayloadOpen = false;
	}

	@action
	toggleEditPayloadModal() {
		this.isEditPayloadOpen = !this.isEditPayloadOpen;
	}
}

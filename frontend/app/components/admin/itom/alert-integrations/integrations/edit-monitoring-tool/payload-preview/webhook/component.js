import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';

export default class AdminItomAlertIntegrationWebhookEditPayloadPreview extends Component {
	@reads('args.model.payload', {}) payload;
	@tracked isEditPayloadOpen = false;

	@action
	openEditModal() {
		set(this, 'isEditPayloadOpen', true);
	}

	@action
	closeEditPayload() {
		set(this, 'isEditPayloadOpen', false);
	}

	get isPayloadPresent() {
		return Object.keys(this.payload).length > 0;
	}

	get formattedPayload() {
		return JSON.stringify(this.payload, null, 2);
	}
}

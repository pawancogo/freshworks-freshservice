import Component from '@glimmer/component';
import { action } from '@ember/object';
import { run } from '@ember/runloop';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';

export default class UiComponentsButtonsActionButtonComponent extends Component {
	@tracked toggleConfirmationModal = false;

	@reads('args.needsConfirmation') requiresConfirmation;

	@action
	clickAction() {
		if (this.requiresConfirmation) {
			this.toggleConfirmationModal = true;
		} else {
			this.args.clickAction();
		}
	}
	@action
	onConfirmed() {
		this.toggleConfirmationModal = false;
		run.next(()  => this.args.clickAction());
	}
}

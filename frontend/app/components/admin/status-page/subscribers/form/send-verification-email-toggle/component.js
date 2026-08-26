import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';

// Verification-email toggle used by recipient forms with explicit OFF confirmation.
// Usage: <Admin::StatusPage::Subscribers::Form::SendVerificationEmailToggle
//   @model={{this.model}}
//   @schema={{SEND_VERIFICATION_EMAIL_SCHEMA}}
//   @isStakeholder={{this.isStakeholder}}
//   @fieldOptions={{hash onToggle=this.onVerificationToggle}} />
export default class SendVerificationEmailToggleComponent extends Component {
	@reads('args.model') model;
	@reads('args.fieldOptions.onToggle') onToggle;
	@reads('args.isStakeholder') isStakeholder;
	@reads('args.schema') schema;

	@tracked showConfirmDialog = false;
	@tracked toggleValue = true;

	constructor(owner, args) {
		super(owner, args);
		this.toggleValue = this.model?.verificationRequired ?? true;
	}

	get value() {
		return this.toggleValue;
	}

	get descriptionKey() {
		return this.schema?.descriptionKey || 'fs.status_page.subscribers.send_verification_email.description';
	}

	get isGroupModel() {
		return this.model?.constructor?.modelName === 'subscriber-group';
	}

	@action
	handleChange(value) {
		// UiToggleSwitch passes the new value on click, but on Enter it passes the *previous* checked state
		// (common toggle bug). When that happens, value === this.toggleValue; real next state is !toggleValue.
		const nextValue = value === this.toggleValue ? !this.toggleValue : value;

		// Toggling OFF requires explicit confirmation before applying the change
		if (!nextValue) {
			this.toggleValue = false;
			this.showConfirmDialog = true;
		} else {
			this.toggleValue = true;
			this.onToggle?.(true);
		}
	}
 
	@action
	onConfirm() {
		this.showConfirmDialog = false;
		this.toggleValue = false;
		this.onToggle?.(false);
	}

	@action
	onCancelConfirm() {
		this.showConfirmDialog = false;
		this.toggleValue = this.model?.verificationRequired ?? true;
	}
}
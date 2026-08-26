import Component from '@glimmer/component';
import { action } from '@ember/object';
import { set } from '@ember/object';
import {tracked} from '@glimmer/tracking';


export default class MandatoryFieldsComponent extends Component {

	@tracked newOptions = [];
	@tracked textMaxLengthReached = false;

	get options() {
		return [...this.newOptions, ...(this.args.defaultOptions || [])]
	}

	get triggerClassName() {
		return `${this.args.property}-dropdown-trigger ${this.textMaxLengthReached ? 'error' : ''}`
	}

	@action
	onFieldChange(val) {
		this.textMaxLengthReached = val.length > this.args.textMaxLength;
		set(this.args.object, this.args.property, val);
		this.args.onFieldChange?.(this.textMaxLengthReached);
	}

	@action
	createOption(val) {
		this.newOptions = [val, ...this.newOptions];
		this.onFieldChange(val);
	}

	@action
	showCreateOptionWhen(val, optArr) {
		return !optArr.find(opt => opt === val);
	}

	@action
	resetFieldProperties() {
		this.newOptions = [];
		this.textMaxLengthReached = false;
	}
}

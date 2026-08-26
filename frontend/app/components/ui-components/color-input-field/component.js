import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { alias, reads } from 'macro-decorators';

export default class ColorInputFieldComponent extends Component {
	@alias('args.model') model;
	@reads('args.propertyName') propertyName;

	updateField(value) {
		if(this.args.onUpdate) {
			this.args.onUpdate(this.model, this.propertyName, value);
		} else {
			set(this.model, this.propertyName, value);
		}
	}

	@action
	onChange(event) {
		this.updateField(event.target.value);
	}

	@action
	onInput(event) {
		this.updateField(event.target.value);
	}
}

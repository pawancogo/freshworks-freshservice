import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { alias, reads } from 'macro-decorators';

export default class ToggleSwitchFieldComponent extends Component {
	@alias('args.model') model;
	@reads('args.propertyName') propertyName;

	@action
	onUpdate(checked) {
		if(this.args.onUpdate) {
			this.args.onUpdate?.(this.model, this.propertyName, checked);
		} else {
			set(this.model, this.propertyName, checked);
		}
	}
}

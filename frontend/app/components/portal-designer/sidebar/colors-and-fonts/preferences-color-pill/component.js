import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class PreferencesColorPillComponent extends Component {
	@tracked colorValue = this.args.value;
	@action
	onChange() {
		this.colorValue = event.target.value;
		this.args.onChange(event);
	}
	@action
	onInput() {
		this.colorValue = event.target.value;
		this.args.onInput(event);
	}
}

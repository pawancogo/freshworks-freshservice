import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class ColorInputComponent extends Component {
	@tracked colorValue = this.args.value;

	get isTransparent() {
		return this.colorValue === '#00000000';
	}

	@action
	onUpdate() {
		this.colorValue = this.args.value;
	}
}
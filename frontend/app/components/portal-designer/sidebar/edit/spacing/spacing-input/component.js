import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { capitalize } from '@ember/string';

//Set the padding value as 0.01 in place of 0 to prevent margin collapsing between parent and children
const ZERO_PADDING_VALUE = 0.01;

export default class SpacingInputComponent extends Component {
	@service('portal-builder') builder;
	selection = this.builder.selection;

	get value() {
		return parseInt(this.selection.get(`styleData.${this.spacingType}${capitalize(this.side)}`));
	}

	get spacingType() {
		return this.args.spacingType;
	}

	get side() {
		return this.args.side;
	}

	@action
	onKeypress(event) {
		if(/[^.,0-9]/.test(event.key)) {
			event.preventDefault();
		}
	}

	@action
	onInput(side, event) {
		const value = parseFloat(event.target.value) || ZERO_PADDING_VALUE;

		this.builder.sendToPortal({
			type: 'styleUpdate',
			ceId: this.builder.selectionId,
      propertyName: `${this.spacingType}-${side}`,
      value: `${value}px`
		});
	}

	@action
	onChange(side, event) {
		// Remove leading and trailing 0s on change
		event.target.value = parseFloat(event.target.value);

		const value = parseFloat(event.target.value) || ZERO_PADDING_VALUE;
		this.builder.updateStyle({
			template: this.builder.templateName,
			elementId: this.builder.selectionId ,
			propertyName: `${this.spacingType}-${side}`,
			value: `${value}px`
		});
	}
}

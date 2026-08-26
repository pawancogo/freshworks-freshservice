import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import { toHex } from 'freshservice/utils/color-utils';

export default class BackgroundColorComponent extends Component {
  @service('portal-builder') builder;
	selection = this.builder.selection; 

	get colorValue() {
		return toHex(this.selection.get('styleData.backgroundColor'));
	}

	@action
	onInput(event) {
		const colorValue = event.target.value;
		this.selection.set('styleData.backgroundColor', colorValue);

		this.builder.sendToPortal({
			type: 'styleUpdate',
			ceId: this.builder.selectionId,
			propertyName: 'backgroundColor',
			value: colorValue
    });
	}

  @action
  onChange() {
		this.builder.updateStyle({
			template: 'home',
			elementId: this.builder.selectionId,
			propertyName: 'background-color',
			value: this.colorValue
		});
  }
}

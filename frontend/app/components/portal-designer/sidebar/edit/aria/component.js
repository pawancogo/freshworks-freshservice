import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class AriaComponent extends Component {
	@service ('portal-builder') builder;

	selection = this.builder.selection;

	@action
	onChange(object, attribute, value) {
		this.builder.sendToPortal({
			type: 'updateAttribute',
			ceId: this.builder.selectionId,
			attribute: attribute,
			value: value
		});
		this.args.onChange(attribute, value);
	}
}
import EditParentComponent from 'freshservice/Class/portal-designer-edit-base';

import { action, set } from '@ember/object';

export default class WidgetComponent extends EditParentComponent {
	selection = this.builder.selection;

	@action
	onPropertyChange(property, value, { cardIndex } = {}) {
		cardIndex = cardIndex || this.selection.get('elementProperties.index');
		var card = this.selection.get('cards').objectAt(cardIndex);
		set(card, property, value);

		var script = `
			<script data-ce-id="default-cards-script">
				CARDS = ${this.builder.stringifiedCards};
			</script>
		`;
		this.builder.updateOrAppendHTML('default-cards-script', script);

		this.builder.sendToPortal({
			type: 'updateCardProperty',
			index: cardIndex,
			property,
			value
		});
	}
}

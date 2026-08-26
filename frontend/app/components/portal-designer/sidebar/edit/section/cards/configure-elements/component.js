import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';

export default class ConfigureElementsComponent extends Component {
  @service('portal-builder') builder;

	selection = this.builder.selection;

	get defaultCards() {
		return this.selection.get('cards').filter(card => !card.isCustom);
	}

	get customCards() {
		return this.selection.get('cards').filter(card => card.isCustom);
	}

	@action
	delete(card) {
		const index = this.selection.get('cards').indexOf(card);
		this.builder.sendToPortal({
			type: 'deleteCard',
			index
		});

		this.selection.get('cards').removeObject(card);

		var script = `
			<script data-ce-id="default-cards-script">
				CARDS = ${this.builder.stringifiedCards};
			</script>
		`;
		this.builder.updateOrAppendHTML('default-cards-script', script);
	}

	@action
	toggle(card) {
		const index = this.selection.get('cards').indexOf(card);
		this.builder.sendToPortal({
			type: 'toggleCard',
			index
		});

		set(card, 'isHidden', !card.isHidden);

		var script = `
			<script data-ce-id="default-cards-script">
				CARDS = ${this.builder.stringifiedCards};
			</script>
		`;
		this.builder.updateOrAppendHTML('default-cards-script', script);
	}
}

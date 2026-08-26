import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

const TEMPLATES = [ 'default', '2', '3' ];
const DEFAULT_CARD_TEMPLATE = 'default';

export default class CardTemplatesComponent extends Component {
	@service('portal-builder') builder;

	selection = this.builder.selection;
	templates = TEMPLATES;
	selectedTemplate = this.selection.get('elementProperties.cardTemplate') || DEFAULT_CARD_TEMPLATE;

	@action
	onCardTemplateChange(object, property, cardTemplate) {
		this.selection.set('elementProperties.cardTemplate', cardTemplate);

		this.builder.sendToPortal({
			type: 'updateAttribute',
			ceId: 'cards-banner',
			attribute: 'data-card-template',
			value: cardTemplate
		})

		this.builder.updateAttribute('home', 'cards-banner', 'data-card-template', cardTemplate)
	}
}
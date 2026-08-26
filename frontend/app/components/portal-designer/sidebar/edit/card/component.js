import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class CardComponent extends Component {
	@service('portal-builder') builder;
	@service intl;

	get parentBreadcrumbText() {
		const sectionType = this.args.parentSectionType;
		if (sectionType === 'custom')
			return this.intl.t('portal_designer.new_section');
		else if (sectionType === 'cards')
			return this.intl.t('portal_designer.card_section');
		return '';
	}

	@action
	selectSection() {
		this.builder.sendToPortal({
			type: 'selectSection',
			ceId: this.builder.selectionId
		});
	}
}
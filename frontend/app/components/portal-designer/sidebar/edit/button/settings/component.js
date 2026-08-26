import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class ButtonComponent extends Component {
	@service('portal-builder') builder;
	@service('portal-designer-translations') translations;

	@tracked isTranslationsModalOpen = false;
	selection = this.builder.selection;

	get text(){
		return this.selection.get('elementProperties.text');
	}

	get link(){
		var link = this.selection.get('elementProperties.link');
		return link === '#' ? '' : link;
	}

	get primaryTranslation() {
		return this.text;
	}

	get translationPath() {
		return this.selection.get('elementProperties.translationPath');
	}

	@action
	onTextChange(object, property, text) {
		this.builder.sendToPortal({
			type: 'updateText',
			childSelector: 'button',
			ceId: this.builder.selectionData.id,
			text: text
		});
		this.translations.updatePrimaryTranslation(this.translationPath, event.target.value);
	}


	@action
	onLinkChange(object, property, link){
		this.builder.sendToPortal({
			type: 'updateAttribute',
			ceId: this.builder.selectionData.id,
			attribute: 'href',
			value: link
		});
		this.builder.updateAttribute(this.builder.templateName, this.builder.selectionData.id, 'href', link);
	}

	@action toggleTranslationsModal() {
		this.isTranslationsModalOpen = !this.isTranslationsModalOpen;
	}

	@action
	onManageTranslationsClick() {
		this.translations.initTextTranslations(this.selection.elementProperties.translationPath);
		this.isTranslationsModalOpen = true;
	}

}
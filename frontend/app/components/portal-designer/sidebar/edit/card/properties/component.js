import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { findTranslation } from 'freshservice/helpers/find-translation';

export default class PropertiesComponent extends Component {
	@service ('portal-builder') builder;
	@service('portal-designer-translations') translations;

	@tracked isTranslationsModalOpen = false;
	@tracked translationsFor;

	selection = this.builder.selection;

	get title() {
		return this.selection.get('elementProperties.title').trim();
	}

	get description() {
		return this.selection.get('elementProperties.description').trim();
	}

	get link() {
		return this.selection.get('elementProperties.link');
	}

	get primaryTranslation() {
		const translation = findTranslation([this.translationPath, this.translations.primaryLanguage.id], {translations: this.translations.customTranslations});
		
		if(!this.isCustom && !translation) {
			return this[this.translationsFor];
		}

		return translation || '';
	}

	get translationPath() {
		return this.selection.get('elementProperties.translationPaths')[this.translationsFor];
	}

	get isCustom() {
		return this.selection.get('elementProperties.isCustom');
	}

	get onImageChangeClosure() {
		const selectionId = this.builder.selectionId;
		// cardIndex is used to update card data in default cards section
		const cardIndex = this.selection.get('elementProperties.index');
		// img element's ceId is used to update card data in custom section
		const imgElementCeId = this.builder.selectionData.childIds?.[0];

		return (image) => {
			this.onImageChange(image, selectionId, cardIndex, imgElementCeId);
		};
	}

	updatePrimaryTranslation(translationFor, value){
		let translationPath = this.selection.get('elementProperties.translationPaths')[translationFor];
		this.translations.updatePrimaryTranslation(translationPath, value);
	}

	updateInitialTranslations(translationsFor, value){
		this.translationsFor = translationsFor;
		if(!this.primaryTranslation){
			this.updatePrimaryTranslation(translationsFor, value)
		}
	}

	@action toggleTranslationsModal() {
		this.isTranslationsModalOpen = !this.isTranslationsModalOpen;
	}

	@action
	onImageChange(imageUrl, selectionId, cardIndex, imgElementCeId) {
		const currentSelectionId = this.builder.selectionId;
		if (currentSelectionId === selectionId) {
			this.selection.set('elementProperties.imageUrl', imageUrl);
		}

		this.builder.sendToPortal({
			type: 'updateAttribute',
			ceId: selectionId,
			childSelector: 'img',
			attribute: 'src',
			value: imageUrl
		});

		this.args.onChange('img', imageUrl, { cardIndex, imgElementCeId });
	}

	@action
	onTitleChange(object, property, title) {
		this.builder.sendToPortal({
			type: 'updateText',
			ceId: this.builder.selectionId,
			childSelector: 'h3',
			text: title
		});

		this.args.onChange('title', title);
		this.updatePrimaryTranslation('title', title);
	}

	@action
	onDescriptionChange(event) {
		var description = event.target.value;

		this.builder.sendToPortal({
			type: 'updateText',
			ceId: this.builder.selectionId,
			childSelector: 'p',
			text: description
		});

		this.args.onChange('content', description);
		this.updatePrimaryTranslation('description', description);
	}

	@action
	onLinkChange(object, property, link) {
		this.builder.sendToPortal({
			type: 'updateAttribute',
			ceId: this.builder.selectionId,
			attribute: 'href',
			value: link
		});
		this.args.onChange('url', link);
	}

	@action
	onManageTranslationsClick(translationsFor) {
		this.translationsFor = translationsFor;
		this.translations.initTextTranslations(this.translationPath);
		this.isTranslationsModalOpen = true;
	}

	@action
	syncCardTranslations(){
		//Checking the below condition to prevent unwanted footer update
		if(Object.keys(this.builder.portalVariables.newDesignerCardTranslations).length){
			var script = `
				<script data-ce-id="default-cards-script">
					CARDS = ${this.builder.stringifiedCards};
				</script>
			`;
			this.builder.updateOrAppendHTML('default-cards-script', script);
		}
	}
}

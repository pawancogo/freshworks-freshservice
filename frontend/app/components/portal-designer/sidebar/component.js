import BuilderActions from 'freshservice/Class/builder-actions';

import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';

import { EDITOR_COMPONENT_PREFIX, COLORS_AND_FONTS } from 'freshservice/constants/portal-designer';
import { GOOGLE_FONT_URL, COLORS_AND_FONTS_COMPONENT_NAME } from 'freshservice/constants/portal-designer/fonts';

export default class SidebarComponent extends BuilderActions {
	@service('portal-designer-translations') portalDesignerTranslations;
	@service('portal-builder') builder;

	@tracked isPlaceholderModalOpen = false;
	@tracked editorComponentName;
	@tracked elementProperties;
	@tracked primaryTranslation;
	@tracked parentSectionType;
	@tracked selectionStyle;
	@tracked selectionData;
	@tracked elementProperties;

	selection = this.builder.selection;

	google_font_url = GOOGLE_FONT_URL;
	constructor() {
		super(...arguments);
		this.registerEventListeners();
		this.portalDesignerTranslations.updatePlaceholderModalStatus(this.placeholderModalStatus);
		this.builder.updateEditorComponentName = this.updateEditorComponentName.bind(this);
		if(this.args.page === COLORS_AND_FONTS)
			this.updateEditorComponentName(COLORS_AND_FONTS_COMPONENT_NAME)
	}

	registerEventListeners() {
		window.addEventListener('message', this.messageEventCallback);
	}

	updateEditorComponent(componentType, componentSubtype, selectionData) {
		var editorComponentName = this.getEditorComponentName(componentType, componentSubtype);

		/* In portal builder, for editor components, on first render, the selection data (which is tracked) is set in constructor
		 * whereas when the editor component is unchanged on selection, e.g. toggling between two custom sections, the selection
		 * data is set on selection. This prevents rerendering before the first render
		 */
		if (editorComponentName === this.editorComponentName)
			this.selection.data = selectionData;
		else
			this.selectionData = selectionData;

		this.editorComponentName = editorComponentName;
	}

	getEditorComponentName(ceType, ceSubtype) {
		return `${EDITOR_COMPONENT_PREFIX}${ceType}${ceSubtype ? `/${ceSubtype}` : ''}`;
	}

	updateEditorComponentName(name) {
		this.editorComponentName = name;
	}

	setTranslationsInfo(placeholders, translationPath, translationText){
		this.portalDesignerTranslations.updatePlaceholders(placeholders);
		this.portalDesignerTranslations.initTextTranslations(translationPath);
		this.primaryTranslation = translationText;
	}

	updateTextInAST(data){
		let translationPath = data.ceData.translationPath;

		this.updateCeTextTranslation(translationPath, data.translation, data.translationText);

		let callbackParams = {
			placeholderMappings: this.portalDesignerTranslations.getPlaceholderMappings(data.ceData.placeholders),
			callback: this.builder.updateCeTextAST,
			translationPath,
			isLiveUpdate: data.isLiveUpdate
		};

		this.builder.update(this.builder.homeAST, data.ceData.id, '', callbackParams);
	}

	updateCeTextTranslation(translationPath, updatedTranslation, updatedTranslationText){
		this.portalDesignerTranslations.updatePrimaryTranslation(translationPath, updatedTranslation);
		this.primaryTranslation=updatedTranslationText;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		window.removeEventListener('message', this.messageEventCallback);
	}

	@action
	updateEvent(data) {
		if(data.ceData.type==='text')
			this.updateTextInAST(data);
		else
      this.builder.update(this.builder.homeAST, data.ceData.id, '');
	}

	@action
	togglePlaceholderEvent(){
		this.portalDesignerTranslations.setCurrentFroalaEditor(null);
		this.portalDesignerTranslations.setPlaceholderForPortal(true);
		this.togglePlaceholderModal();
	}

	@action
	placeholderModalStatus(){
		return this.isPlaceholderModalOpen;
	}

	@action
	togglePlaceholderModal(){
		this.isPlaceholderModalOpen = !this.isPlaceholderModalOpen;
	}

	@action
	messageEventCallback(event){
		if (event.origin !== window.location.origin) return;

		const {
			action: actionName,
			ceData: { type, subtype, id, templateName, placeholders, translationPath, childIds } = {},
			styleData,
			parentSectionType,
			elementProperties,
			cards,
			ariaAttributes
		} = event.data;

		if (actionName === 'edit') {
			var selectionData ={
				id,
				styleData,
				templateName,
				childIds,
				cards: A(cards),
				elementProperties,
				ariaAttributes
			};
			this.parentSectionType = parentSectionType;
			this.updateEditorComponent(type, subtype, selectionData);
			this.selectionStyle = styleData;

			if(type==='text')
				this.setTranslationsInfo(placeholders, translationPath, event.data.translationText)

		} else if(actionName){
			(this[actionName] || this[`${actionName}Event`])?.(event.data);
		}
	}
}

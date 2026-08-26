import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { ADMIN_LANG_URL, SANITIZE_OPTIONS } from 'freshservice/constants/portal-designer';
import { unescapeAndSanitize } from 'freshservice/helpers/unescape-and-sanitize';

export default class PortalDesignerCustomTranslationsComponent extends Component {
	@service store;
	@service intl;
	@service flashMessages;
	@service('portal-designer-translations') portalDesignerTranslations

	isSupportedLangsAvailable = this.portalDesignerTranslations.supportedLanguages.length ? true : false
	adminLangPath = ADMIN_LANG_URL;
	localeValueMapping={};
	primaryLangCode = this.portalDesignerTranslations.primaryLanguage.id;
	primaryLangText = this.portalDesignerTranslations.primaryLanguage.value;
	langPath = this.portalDesignerTranslations.translationsLangPath;
	@tracked supportedLanguages;
	@tracked customLanguages;
	@tracked customTranslations;
	@tracked langArr = [];
	@tracked languageOptions=[];

	get updatedDropDownChoices(){
		return  this.languageOptions.filter(option=>(this.localeValueMapping[option.code] === undefined && option.code !== this.primaryLangCode));
	}

	get selectedLanguages(){
		return this.langArr;
	}

	get constructLanguageOptions(){
		return Object.keys(this.supportedLanguages).map(key=>({code:key, name:this.supportedLanguages[key]}));
	}

	constructor(){
		super(...arguments);
		this.supportedLanguages = this.constructNameValueMappings(this.portalDesignerTranslations.supportedLanguages); //? locale=>expansion Ex: en=>English

		this.customTranslations = deepCloneNestedObject(this.portalDesignerTranslations.customTranslations);

		this.localeValueMapping = deepCloneNestedObject(this.portalDesignerTranslations.translationMappings); //? locale=>translation

		this.languageOptions = this.constructLanguageOptions;

		this.customLanguages = this.updatedDropDownChoices;

		this.updateLangArr();
	}

	constructNameValueMappings(languages){
		return languages.reduce((acc, language)=>{
			acc[language["id"]] = language["value"];
			return acc;
		}, {});
	}
	updateLangArr(){
		let customLangArr=[];
		/* eslint-disable no-unused-vars */
		for(let locale in this.localeValueMapping){
			if(locale!==this.primaryLangCode)
				customLangArr.push({code:locale, name:this.supportedLanguages[locale]});
		}

		this.langArr = customLangArr;
	}

	updateTranslations(langCode, value){
		value = unescapeAndSanitize([value, SANITIZE_OPTIONS]);
		let pathArr=`${langCode}.${this.langPath}`.split('.');
			pathArr.reduce((prev, curr, i)=>{
				if(i===pathArr.length-1){
					prev[curr] = value;
					return prev;
				}
				return prev[curr] = prev[curr] || {};
			}, this.customTranslations)
	}

	@action
	onLanguageSelect(lang){
		this.localeValueMapping[lang.code]='';
		this.updateTranslations(lang.code, '');
		this.langArr = [...this.langArr, lang];
		this.customLanguages = this.updatedDropDownChoices;
	}

	@action
	onDeleteTranslation(langCode){
		delete this.localeValueMapping[langCode];
		this.updateTranslations(langCode, null); //? resetting value from translation obj
		this.updateLangArr(); //? updating custom language cards
		this.customLanguages = this.updatedDropDownChoices;//? updating dropdown choices
	}

	@action
	onModalSave(){
		this.portalDesignerTranslations.updateCustomTranslations(this.customTranslations);
		this.portalDesignerTranslations.updateUnsavedChanges();
		this.args.updateSecondaryTranslationsCount?.();
		this.args.syncCardTranslations?.();
		this.args.toggleModal();
		this.flashMessages.info(this.intl.t('portal_designer.save_translations_toast'));
	}

	@action
	onTranslationUpdate(langCode, value){
		this.localeValueMapping[langCode]=value;
		this.updateTranslations(langCode, value);
	}

}

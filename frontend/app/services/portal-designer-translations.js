import Service from '@ember/service';
import { set } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { findTranslation } from 'freshservice/helpers/find-translation';
import { unescapeAndSanitize } from 'freshservice/helpers/unescape-and-sanitize';
import PLACEHOLDERS_LIST from 'freshservice/constants/portal-designer/designer-placeholders';
import { FROALA_TOOLBAR_OPTIONS_CUSTOM_TRANSLATIONS} from 'freshservice/constants/froala-editor/customTranslations';
import { SANITIZE_OPTIONS } from 'freshservice/constants/portal-designer';

const insertPlaceholder = function(key) {
    let placeholder=key.slice(2,-2)
    let placeholderVal = `%{${placeholder.split('.')[1]}}`
    return '<span class="placeholder-text" data-ce-intl-placeholder="' + placeholder + '">' + placeholderVal + '</span>';
}

const onPlaceholderSelect = function(val){
    if(!this) return;
    this.selection.save();
    this.selection.restore();
    this.html.insert(insertPlaceholder(val), true);
	this.events.trigger('contentChanged', [], true);
    this.$el.focus(); //to focus the editor, after insert
}

export default class PortalDesignerTranslationsService extends Service {
	@service intl;
	@service store;
    @service('portal-builder') builder;

    @tracked placeholderForPortal=false;

    currentFroalaEditor;
    froalaCommandAfterCallback;
    placeholderModalStatus;
    usedPlaceholders=[];
	DESIGNER_PLACEHOLDERS = PLACEHOLDERS_LIST(this.intl)
    placeholdersData = this.DESIGNER_PLACEHOLDERS;
    customTranslations;
    primaryLanguage;
    supportedLanguages=[];
    translationsLangPath;
    portalId;

    constructor() {
        super(...arguments);
        this.fetchLanguages.perform();
    }

    get allowedPlaceholderOptions(){
        if(this.placeholderForPortal) return this.DESIGNER_PLACEHOLDERS;
        let options = deepCloneNestedObject(this.DESIGNER_PLACEHOLDERS);
        if(!this.usedPlaceholders.length){ //if no placeholders have been used
            options = options.map(category=>{
                set(category, "placeholders", []);
                return category;
            })
            return options;
        }
        options = options.map(category=>{
            let availablePlaceholders = category.placeholders.filter(placeholder=>this.usedPlaceholders.includes(placeholder.value));
            set(category, 'placeholders', availablePlaceholders)
            return category;
        })
        return options;
    }

    get froalaOptions(){
        let options = FROALA_TOOLBAR_OPTIONS_CUSTOM_TRANSLATIONS.fieldOptions;
        options['customButtonsArray'][0].register = this.registerTranslationPlaceholder;
        options.events['commands.after'] = this.froalaCommandAfterCallback;
        return options;
    }

    get translationMappings(){ //? locale=>translation mapping specific to current text element
        //* translationsLangPath property should be updated before using this.

        let path = this.translationsLangPath;
        let translations = this.customTranslations;
        let mapping = {};

        /* eslint-disable no-unused-vars */
        for(let locale in translations){
            if(locale === this.primaryLanguage.id) continue;
            let translation = findTranslation([path, locale], {translations})
            if(translation === "" || translation) mapping[locale]=translation;
        }

        return mapping;
    }

    registerTranslationPlaceholder(){
        this.froalaEditor.DefineIcon('placeholder_modal', {
            NAME: 'Insert Placeholder',
            template : 'text'});

        this.froalaEditor.RegisterCommand('placeholder_modal', {
            title: 'Placeholder options',
            focus: true,
            undo: false,
            refreshAfterCallback: true
          });
    }

		updateDataFromModel(){
			set(this, 'customTranslations', this.builder.currentModel.translations);
			set(this, 'portalId', this.builder.currentModel.get('portal_id'))
		}

		updateUnsavedChanges(){
			this.builder.initUnsavedChanges();
			set(this.builder.unsavedChanges, 'content.translations', this.customTranslations);
		}

    updateCustomTranslations(translations){
        set(this, 'customTranslations', translations);
    }

    //?This updates custom translations based on available supported langs and primary lang
    updateAvailableTranslations(){
        let translations = this.customTranslations;

        let filteredTranslations = {};
        let supportedLocales = this.supportedLanguages.map(lang=>lang.id);

        /* eslint-disable no-unused-vars */
        for(let locale in translations){
            if(supportedLocales.includes(locale) || this.primaryLanguage.id===locale)
                filteredTranslations[locale] = translations[locale];
        }

        this.updateCustomTranslations(filteredTranslations);
    }

    addPlaceholder(placeholder){
        if(this.currentFroalaEditor)
            onPlaceholderSelect.call(this.currentFroalaEditor, placeholder);
        else
            this.builder.sendToPortal({type:"placeholderUpdate", placeholder})
    }

    updateTranslation(path, value){
		value = unescapeAndSanitize([value, SANITIZE_OPTIONS]);
        let pathArr=path.split('.');
        pathArr.reduce((prev, curr, i)=>{
            if(i===pathArr.length-1){
                prev[curr] = value;
                return prev;
              }
              return prev[curr] = prev[curr] || {};
        }, this.customTranslations)

        this.updateCustomTranslations(this.customTranslations);
		this.updateUnsavedChanges();
    }

    updateUsedPlaceholders(usedPlaceholders){
        this.usedPlaceholders = usedPlaceholders;
    }

    updatePlaceholders(usedPlaceholders){
		let placeholdersList=usedPlaceholders.map(placeholder=>`{{${placeholder}}}`);
		this.updateUsedPlaceholders(placeholdersList);
	}

    getPlaceholderMappings(usedPlaceholders){
        let placeholderMappings={};
		let usedPlaceholdersArr=[];

		//?this.usedPlaceholders will contain only unique data
		usedPlaceholders.forEach(placeholder=>{
			let placeholderArr=placeholder.split('.');
			placeholderMappings[placeholderArr[1]]=placeholder;
			usedPlaceholdersArr.push(`{{${placeholder}}}`);
		})

		this.updateUsedPlaceholders(usedPlaceholdersArr);

        return placeholderMappings;
    }

    setCurrentFroalaEditor(editor){
        this.currentFroalaEditor = editor;
    }

    setPlaceholderForPortal(value){
        this.placeholderForPortal=value;
    }

    setFroalaCommandAfter(callback){
        this.froalaCommandAfterCallback=callback;
    }

    updatePlaceholderModalStatus(fn){
        this.placeholderModalStatus=fn;
    }

    setPrimaryLanguage(language){
        set(this, 'primaryLanguage', language);
    }

    setSupportedLanguages(languages){
        set(this, 'supportedLanguages', languages);
    }

    initTextTranslations(langPath){
        set(this, 'translationsLangPath', langPath);
    }

    updatePrimaryTranslation(translationPath, value){
        let primaryLocale = this.builder.portalVariables.currentLocale;
        let path = `${primaryLocale}.${translationPath}`;
        this.updateTranslation(path, value);
    }

    @task(function*(){
        let allLanguages = yield this.store.query('language',{portal_id:this.portalId, supported:true});
        let primaryLanguage;
        let supportedLangArr = allLanguages.toArray().reduce((acc,model)=>{
            let lang = deepCloneNestedObject(model);

            lang.id=model._internalModel._id;

            if(lang.primary)
                primaryLanguage=lang; //?storing primary seperately
            else
                acc.push(lang); //?skipping primary lang

            return acc;
        }, []);

        this.setPrimaryLanguage(primaryLanguage);
        this.setSupportedLanguages(supportedLangArr);
        this.updateAvailableTranslations();

    }) fetchLanguages;
}

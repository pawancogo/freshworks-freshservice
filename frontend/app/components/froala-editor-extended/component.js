import { tracked } from '@glimmer/tracking';
import { get, action, setProperties } from '@ember/object';
import { isArray } from '@ember/array';
import { inject as service } from '@ember/service';
import { addListener } from '@ember/object/events';
import { isNone } from '@ember/utils';
import { run } from '@ember/runloop';
import { htmlSafe, isHTMLSafe } from '@ember/template';

import { reads } from 'macro-decorators';

import svgJar from 'freshservice/helpers/svg-jar';
import FroalaEditorComponent from 'ember-froala-editor/components/froala-editor';
import { froalaArg } from 'ember-froala-editor/helpers/froala-arg';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';
import { scrollFieldToFocus, trimNewlineAtEnd } from 'freshservice/utils/common';
import textDirection from 'freshservice/utils/text-direction-editor';
import { LARGE_IMAGE_ERROR, LIGHT_THEME_PALETTE_COLORS, DARK_THEME_PALETTE_COLORS } from 'freshservice/constants/froala-editor/all';
import { convertTinyMceContentToFroala } from 'freshservice/utils/froala-util';

// include language in fieldOptions
const froalaLocaleMap = {
	'ja-jp': 'ja',
	'nb-no': 'nb',
	'pt-br': 'pt_br',
	'pt-pt': 'pt_pt',
	'ru-ru': 'ru',
	'sv-se': 'sv',
	'zh-cn': 'zh_cn',
	'zh-tw': 'zh_tw'
};

const FROALA_THEME_MAP = {
	light: 'light',
	dark: 'dark'
}

export default class FroalaEditorExtended extends FroalaEditorComponent {
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service currentTheme;

	update = this.args.update;
	options = this.froalaOptions;

	@tracked targetElement = null;
	@tracked froalaEditor = null;

	@tracked codeInsertModal = false;
	@tracked cannedResponseModal = false;
	@tracked uploadingImageCount = 0;
	@tracked uploadedImageCount = 0;

	@tracked showWritingAssistIcon = false;
	@tracked disableWritingAssistSelect = true;
	@tracked disableFroalaEditor = false;
	@tracked editorInstance;

	@reads('froalaOptions.canShowBackButton') canShowBackButton;
	@reads('froalaOptions.backButtonText') backButtonText;
	@reads('currentTheme.isDarkTheme') isDarkTheme;

	get isForcedLightTheme() {
		return this.args.fieldOptions?.forcedLightTheme;
	}

	get froalaTheme() {
		return (!this.isForcedLightTheme && this.isDarkTheme) ? FROALA_THEME_MAP.dark : FROALA_THEME_MAP.light;
	}

	get editorTextColors() {
		return (!this.isForcedLightTheme && this.isDarkTheme) ? DARK_THEME_PALETTE_COLORS : LIGHT_THEME_PALETTE_COLORS;
	}

	get editorBackgroundColors() {
		return (!this.isForcedLightTheme && this.isDarkTheme) ? DARK_THEME_PALETTE_COLORS : LIGHT_THEME_PALETTE_COLORS;
	}

	get froalaOptions() {
		let componentInstance = this;
		let fieldOptions = this.args.fieldOptions;

		this.setFroalaThemeOptions(fieldOptions);
		fieldOptions.events['codeView.update'] = this.addClickEventListeners;

		fieldOptions.events['initialized'] = () => this.onEditorInitialized();

		if (fieldOptions.retainCursorPosition) {
			// This event will be triggered on updating editor content through external actions
			fieldOptions.events['html.set'] = () => {
				this.options.contentChangeCallback?.();
			}

			fieldOptions.events['focus'] = function() {
				componentInstance.restoreCursorPosition(this);

				// componentInstance.options is always referring to the last opened editor
				this.component?.options.onEditorFocus?.(this);
			}

			fieldOptions.events['blur'] = function() {
				componentInstance.saveCursorPosition(this);
			}
		}

		fieldOptions.events['image.beforeUpload'] = () => {
			this.uploadingImageCount += 1;
		}

		fieldOptions.events['image.inserted'] = (image) =>  {
			this.uploadedImageCount += 1;
			// Adding data-id attributes to attachments. Used in JIRA.
			image.attr('data-id', image.attr('fileid'));
		}

		/**
		 * Applying theme color changes to the clipboardHtml content after paste Cleanup
		 */
		fieldOptions.events['paste.afterCleanup'] = (clipboardHtml) => {
			clipboardHtml = this.getThemedContent(clipboardHtml);
			if (fieldOptions.replaceWithSpanForPaste) {
				clipboardHtml = this.replaceWithSpan(clipboardHtml);
			}
			return clipboardHtml;
		}

		return {
			...fieldOptions,
			language: this.language,
			tabSpaces: 0
		};
	}

	get themedContent() {
		const content = get(this.args.object, this.args.propertyName);
		return this.getThemedContent(content);
	}

	getThemeColors(colors) {
		if (this.froalaTheme === FROALA_THEME_MAP.light) {
			return colors;
		}

		return colors.map((color) => {
			if(color === 'REMOVE') {
				return 'REMOVE';
			}
			return this.currentTheme.getThemeColor(color);
		});
	}

	setFroalaThemeOptions(options) {
		options.theme = this.froalaTheme;
		options.colorsText = this.editorTextColors;
		options.colorsBackground = this.editorBackgroundColors;
	}

	onEditorInitialized() {
		this.addEventListeners();
		this.args.onEditorInsert?.(this);

		// Its not suggestible to pass onEditorInsert from dynamic form for addon to here, Also we are passing all the events from fieldOptions only.
		this.args.fieldOptions?.onEditorInsert?.(this);

		if(this.args.fieldOptions?.focusOnInit) {
			this.focusAndScrollIntoView();
		}

		//Convert TinyMCE content to Froala content only for accounts in which rediskey modern_text_editor_enabled_previously is set to true
		if (this.currentAccount.modernTextEditorEnabledPreviously) {
			convertTinyMceContentToFroala(this.editor);
		}

		if (this.options.toolbarButtons?.includes?.('codeInsert')) {
			this.addClickEventListeners();
		}

		// TODO: Implement `wrapFont` flow via boolean config, which is currently done via custom events
		// if (this.args.fieldOptions?.wrapFontOnInit) {
		// 	this.applyFontStyle();
		// 	this.froalaOptions.events['paste.beforeCleanup'] = this.pasteCleanUp;
		// 	this.froalaOptions.events['keydown'] = this.keydownHandler;
		// 	this.wrapContentWithFont();
		// }
	}

	detectTextDirection() {
		try {
			let editorNode = this.editor.selection.get().anchorNode;
			let editorText = editorNode.nodeValue;
			if (!isNone(editorText)) {
				editorNode.parentNode.setAttribute('dir', textDirection(editorText));
			}
		} catch (e) {
			return false;
		}
	}

	get imageUploadCompleted() {
		return this.uploadingImageCount === this.uploadedImageCount;
	}

	get language() {
		let locale = this.currentUser.userData.language;
		return froalaLocaleMap[locale] || locale;
	}

	get emailFontSettings() {
		return {
			fontFamily: this.currentAccount.EmailFontSettings?.['font-family'],
			fontSize: this.currentAccount.EmailFontSettings?.['font-size']
		}
	}

	get propertyOptions() {
		let options = {};
		/* eslint-disable no-unused-vars */
		for (let propertyName in this) {
			const hasOwnProperty = Object.prototype.hasOwnProperty.call(this.froalaEditor.DEFAULTS, propertyName);

			if (hasOwnProperty) {
				options[propertyName] = this[propertyName];
			}
		}
		return options;
	}

	get argumentOptions() {
		let options = {};
		/* eslint-disable no-unused-vars */
		for (let argumentName in this.args) {
			const hasOwnProperty = Object.prototype.hasOwnProperty.call(this.froalaEditor.DEFAULTS, argumentName);

			if (hasOwnProperty) {
				options[argumentName] = this.args[argumentName];
			}
		}
		return options;
	}

	get froalaEditorId() {
		return this.options.id || this.args.labelId;
	}

	//This is for showing the content assist at the footer of the editor
	get canShowFreddyEditorCopilot() {
		return this.options.freddyCopilotOptions?.length && this.options.freddyCopilotOptions.includes('writing-assistant');
	}

	constructor() {
		super(...arguments);
		this.importFroalaEditor();
	}

	importFroalaEditor() {
		// dynamically import froala
		import('froala-editor').then(
			(module) => {
				this.froalaEditor = module.default;
				// below line sets locale values to froala object exported from froala npm package
				this.froalaEditor.LANGUAGE = window.FroalaEditor.default.LANGUAGE;
				this.updateFroalaOptions();
			});
	}

	updateFroalaOptions() {
		if (this.options?.useDivOnEnter) {
			this.options.enter = this.froalaEditor.ENTER_DIV;
		}
	}

	replaceWithSpan(clipboardHtml) {
		let container = document.createElement('div');
		container.innerHTML = clipboardHtml;

		let firstElement = container.firstChild;

		// If the first element is a <div> or <p>, replace it with <span>
		// to prevent extra line breaks when pasting
		if (firstElement instanceof HTMLElement && (firstElement.tagName.toLowerCase() === 'div' || firstElement.tagName.toLowerCase() === 'p')) {
			firstElement.outerHTML = firstElement.outerHTML.replace(/<(\w+)(.*?)>/, '<span$2>').replace(/<\/\w+>/, '</span>');
		}

		return container.innerHTML;
	}

	willDestroy() {
		this.codeInsertModal = false;
		this.cannedResponseModal = false;
		this.showWritingAssistIcon = false;
		this.destroyEditor();
	}

	openCodeSnippet(event) {
		this.editor && this.editor.selection.save();

		setProperties(this, {
			codeInsertModal: true,
			targetElement: event ? event.target : null
		});
	}

	openCannedResponse(/*event*/) {
		this.editor && this.editor.selection.save();
		this.cannedResponseModal = true;
	}

	insertAtCursor(content) {
		if (content) {
			this.editor.selection.restore();
			this.editor.html.insert(content);
			this.editor.undo.saveStep();
		}
	}

	// custom event listener method to insert froala content from external button
	hookCustomEvents() {
		let target = this.options.id ? document.getElementById(this.options.id) : window
		// custom event listener method to insert froala content from external button
		if (this.options.hasCustomEvents) {
			this.options.customEventsArray.forEach(customEvent => {

				if(customEvent['event'] === 'wrapFont') { // wrapFont event
					customEvent['callback'] = this.wrapContentWithFont;
					this.applyFontStyle();
					this.froalaOptions.events['paste.beforeCleanup'] = this.pasteCleanUp;
					this.froalaOptions.events['keydown'] = this.keydownHandler;
					this.froalaOptions.events['keyup'] = this.detectTextDirection.bind(this);
					this.froalaOptions.events['image.error'] = this.imageUploadError;
				} else if (customEvent['event'] === 'handlePasteCleanupAndText') { //TODO: Refactor this code
				 // sending this customEvent will set some default customEvents to the froala Editor. Support bug: https://freshworks.freshrelease.com/ws/FS/tasks/FS-174929
					this.froalaOptions.events['paste.beforeCleanup'] = this.pasteCleanUp;
					this.froalaOptions.events['keydown'] = this.keydownHandler;
					this.froalaOptions.events['keyup'] = this.detectTextDirection.bind(this);
					this.froalaOptions.events['image.error'] = this.imageUploadError;
				}

				if(target) {
					addListener(target,
						customEvent['event'],
						() => { customEvent['callback'](this); });
				}
			});
		}
	}
	//custom buttons to show custom buttons in froala toolbar
	hookCustomButtons(){
		if(this.options.hasCustomButtons){
			this.options.customButtonsArray.forEach(customButton => {
				customButton.register.call(this);
			});
		}
	}

	// this.editor will contain the recent editors reference.
	// If mltiple editors are present in a page, using this.editor will keep refer to the recently opened editor even if we try to type inside old editors
	//  thus using the editor instance returned by frola event instead which will always refer to the editor we are currently interacting with
	saveCursorPosition(editor) {
		editor?.selection.save();
	}

	restoreCursorPosition(editor) {
		if (!this.isMicrosoftSpellerHasSelection()) editor?.selection.restore();
	}

	focusAndScrollIntoView() {
		const froalaElement = this.editor.el;
		const closestParentSelector = this.args.fieldOptions?.closestParentToScrollTo;
		if(froalaElement) {
			const froalaParentToScrollTo = froalaElement.closest(closestParentSelector) || froalaElement;

			if(closestParentSelector) {
				scrollFieldToFocus(froalaParentToScrollTo, 110, 0, 'smooth');

				// have to wait till smooth scroll to view VQA ask, before focusing editor
				run.later(() => froalaElement.focus(), 500);
			} else {
				froalaElement.focus();
			}

		}
	}

	isMicrosoftSpellerHasSelection() {
		const microsoftEditorExt = {
			containerClass: 'ms-editor-squiggler',
			stringClass: 'ms-squiggle',
			highlightedClass: 'hl'
		};

    let microsoftSpellingExtnContainer = document.querySelector(`.${microsoftEditorExt.containerClass}`);
    return microsoftSpellingExtnContainer?.shadowRoot?.querySelector(`.${microsoftEditorExt.stringClass}.${microsoftEditorExt.highlightedClass}`);
  }

	getThemedContent(content) {
		return this.isForcedLightTheme ? content : this.currentTheme.getThemedContent(content);
	}

	getLightThemeContent(content) {
		return this.isForcedLightTheme ? content : this.currentTheme.getLightThemeContent(content);
	}

	@action createEditor(element, [options]) {
		let editor = new this.froalaEditor(element, options);
		if (this.options.onFroalaEditorIniated) {
			this.options.onFroalaEditorIniated(editor, this.froalaEditor);
		}
	}

	@action
	insertFroala(element, [options]) {
		this.createEditor(element, [options]);

		let toolbarButtons = this.options.toolbarButtons;
		this.addInsertCannedResponseButton(toolbarButtons); // Insert canned response btn
		this.addInsertCodeInsertButton(toolbarButtons); // Insert code insert btn
		if(this.currentUser.hasWritingAssistantEnabled()) {
			this.addInsertFreddyWritingAssistButton(toolbarButtons);
		}
	}

	@action
	addInsertCannedResponseButton(toolbarButtons) {
		// TODO: remove the following 2 statements after `msp_canned_resp_ui_v2` feature is GA
		const canShowCannedResponse = this.currentAccount.mode !== 'msp' || (this.currentAccount.mode === 'msp' && this.currentAccount.hasTempFeature('msp_canned_resp_ui_v2'));
		if (!canShowCannedResponse) return;
		let crCheck = (arr) => arr.includes?.('insertCannedResponse');
		let flatToolbarButtons = !isArray(toolbarButtons)
			&& Object.values(toolbarButtons).map((obj) => obj.buttons).flat()
		let isCannedResponseEnabled = crCheck(toolbarButtons) || crCheck(flatToolbarButtons);
		if (isCannedResponseEnabled) {
			this.registerInsertCannedResponse();
		}
	}

	@action
	addInsertCodeInsertButton(toolbarButtons) {
		if (toolbarButtons?.includes?.('codeInsert')) {
			this.registerCodeInsert();
			this.addClickEventListeners();
		}
	}
	//TODO:ITOM: Remove the code related to adding Writing Assistant in toolbar
	/**
	 * Method to check for the option of writing-assistant either for the toolbar or footer
	 * Based on the passed option, either toolbar icon will be added or footer will be added to the editor
	 * @param {*} toolbarButtons
	 */
	addInsertFreddyWritingAssistButton(toolbarButtons) {
		let writingAssistantCheck = (arr) => arr.includes?.('writing-assistant');
		let flatToolbarButtons = !isArray(toolbarButtons)
			&& Object.values(toolbarButtons).map((obj) => obj.buttons).flat()
		const canShowFreddyWritingAssist = writingAssistantCheck(toolbarButtons) || writingAssistantCheck(flatToolbarButtons);
		this.showWritingAssistIcon = false;
		if (canShowFreddyWritingAssist) {
			this.registerWritingAssistant();
			//later is used because we need to wait for the toolbar to render
			//before we try to replace it with the assist dropdown
			run.later(() => {
				//This is for showing the content assist DD in the editor toolbar
				const element = document.querySelector('[data-cmd="writing-assistant"]');
				this.showWritingAssistIcon = true;
				this.disableWritingAssistSelect = this.editor.core.isEmpty();
				//Since this.editor is not declared anywhere and we have to pass the editor in the template, need to
				// re-instantiate in a different variable with a @tracked.
				this.editorInstance = this.editor;
			}, 100);
		}
	}

	/**
	 * Overwriting Froala's setupEditor method to modify the custom update event
	 * to set the light theme colors for the property value. Changed only
	 * `this.editor.events.on(this.updateEvent, )` but need to overwrite the whole method
	 * because we cannot remove an attached event listener unless we destroy the editor.
	 * [!INFO] Need to handle this whenever we upgrade ember-froala-editor
	 */
	@action
	setupEditor(editor, initEventName, initEventCallback, ...args) {
		// Add a reference to each other so they accessible from either
		editor.component = this;
		this.editor = editor;

		// Handle the initial @disabled state
		// Note: Run before the event callbacks are added,
		//       so the @on-edit-off callback isn't triggered
		if (this.args.disabled) {
			this.editor.edit.off();
		}

		// Call the combinedCallbacks getter once
		let callbacks = this.combinedCallbacks;

		// Add event handler callbacks, passing in the editor as the first arg
		for (let eventName in callbacks) {
			this.editor.events.on(eventName, froalaArg(callbacks[eventName]));
		}

		// Add update callback when a setter is passed in
		if (this.update) {
			this.editor.events.on(this.updateEvent, () => {
				const content = htmlSafe(editor.html.get());
				const lightThemeContent = this.getLightThemeContent(content);

				this.update(lightThemeContent, editor);
			}, true); // true = run first
		}

		// Add destroyed callback so the editor can be unreferenced
		this.editor.events.on('destroy', froalaArg(this.teardownEditor), false); // false = run last

		// Since we overrode this event callback,
		// call the passed in callback(s) if there are any
		if (typeof initEventCallback === 'function') {
			// Mimic default behavior by binding the editor instance to the called context
			initEventCallback.bind(editor)(...args);
		}
		if (typeof callbacks[initEventName] === 'function') {
			// Mimic a typical on-* callback by passing in the editor as the first arg
			callbacks[initEventName](editor, ...args);
		}
	}

	@action
	addEventListeners() {
		this.hookCustomEvents();
		this.hookCustomButtons();

		this.editor?.events.on('drop', function (event) {
			let isImgDragged, draggedFiles = event?.originalEvent?.dataTransfer?.items;

			for (let i = 0; i < draggedFiles.length; i++) {
				isImgDragged = this.opts?.dragAllowedTypes?.includes(draggedFiles[i].type);
				if(!isImgDragged) { //file which isn't image
					event.stopPropagation();
					event.preventDefault();
					return false;
				}
			}
		}, true)
	}

	@action
	addClickEventListeners() {
			let elements = this.editor?.$el[0]?.querySelectorAll('[rel="highlighter"]');
			for (let i = 0; i < elements?.length; i++) {
				if (!elements[i].getAttribute('eventAdded')) {
					elements[i].setAttribute('contenteditable', false);
					elements[i].addEventListener('click', this.openCodeSnippet.bind(this));
					elements[i].setAttribute('eventAdded', true);
				}
			}
	}

	/*
	When the froala editor element renders, font related styles applied to the wrapper element in froala
	only if custom event has wrapFont.
	*/
	@action
	applyFontStyle() {
		let froalaEditor = this.editor.$el[0];
		froalaEditor.style.fontFamily = this.emailFontSettings.fontFamily;
		froalaEditor.style.fontSize = this.emailFontSettings.fontSize;
	}

	/*
		It will remove the pasted content font family and size, in order to inherit custom font family
	*/
	@action
	pasteCleanUp(clipboardHtml) {
		let descendentElements, i, e, pastedContent = document.createElement('div');
		pastedContent.innerHTML = clipboardHtml;

		descendentElements = pastedContent.getElementsByTagName('*');

		for (i = 0; i < descendentElements.length; ++i) {
			e = descendentElements[i];
			e.style.fontFamily = 'inherit';
			e.style.fontSize = 'inherit';

			if(e.style.position) {
				e.style.removeProperty('position');
			}
			if (e.tagName.toLocaleLowerCase() === 'li') {
				e.style.whiteSpace = 'unset'; // trim additional whitespace of element
			}
			let editorText = e.textContent;
			if (!isNone(editorText)) {
				e.setAttribute('dir', textDirection(editorText));
			}
		}

		return pastedContent.innerHTML;
	}

	/*
		It will remove the outer div element in froala editor content if the all texts get deleted
	*/
	@action
	keydownHandler(event) {
		if(event.keyCode === keyStrokes.BACKSPACE) { //Backspace Event
			let domElm = document.createElement('div')
			domElm.innerHTML = this.editor.html.get();

			//Froala editor text
			if(domElm.innerText === '') {
				this.editor.html.set(''); //set froala editor content empty
			}
		}
	}

	@action
	imageUploadError(error, response) {
		let errorMessage = response && JSON.parse(response)?.error;

		// Check if the error message matches with response message
		if (error.code === 2 && errorMessage === LARGE_IMAGE_ERROR) {
			// Get element that displays the error message”
			let element = document.querySelector('.fr-active.fr-error .fr-message');

			if (element) {
				// Override error message
				element.innerHTML = this.intl.t('fs.validation.image_dimension_error_message');
			}
			return false;
		}
	}

	/*
	this.editor.html.get only returns the content within the wrapper element
	In order to apply style, we wrapping editor content with a div with font styles
	*/

	@action
	wrapContentWithFont(froalaEditor) {
		let existingContent = froalaEditor?.editor?.html.get();

		if (existingContent?.length) {
			existingContent = this.getLightThemeContent(existingContent);
			let content = `<div style="font-family: ${this.emailFontSettings.fontFamily}; font-size: ${this.emailFontSettings.fontSize}; ">${existingContent}</div>`;
			froalaEditor.args.object[this.args.propertyName] = content;
		}
	}

	@action
	insertCodeIntoEditor(description, targetElement, selectedLanguage, actionType, langCode) {
		if (!targetElement) {
			let tempDiv = document.createElement('div');
			let preTag = document.createElement('pre');
			let lineBreak = document.createElement('p');

			description = description.replace(/\t/g, '  ');
			preTag.setAttribute('contenteditable', false);
			lineBreak.innerHTML = '<br/>';
			preTag.setAttribute('rel', 'highlighter');
			preTag.setAttribute('data-code-brush', selectedLanguage);
			preTag.setAttribute('code-brush', langCode);
			preTag.innerText = description;
			tempDiv.appendChild(preTag);
			tempDiv.appendChild(lineBreak);
			this.insertAtCursor(tempDiv.outerHTML);
		} else {
			if (actionType === 'delete') {
				targetElement.remove();
				this.editor.undo.saveStep();
			} else {
				targetElement.innerText = description ? description : targetElement.innerText;
				targetElement.setAttribute('data-code-brush', selectedLanguage);
				targetElement.setAttribute('code-brush', langCode);
				this.editor.undo.saveStep();
			}
		}
		this.addClickEventListeners();
		this.codeInsertModal = false;
	}

	@action
	updateFroala(element, [content, disabled]) {
		content = this.getThemedContent(content);
		this.updateEditorContent(element, [content]);
		this.updateDisabledState(element, [disabled]);
		this.disableWritingAssistSelect = this.editor.core.isEmpty();
		this.options.contentChangeCallback?.();
	}

	/**
	 * Updates the editor theme and content when global theme is changed
	 */
	@action
	applyThemeUpdateChanges(element) {
		let themedContent = this.themedContent;
		!isHTMLSafe(themedContent) && (themedContent = htmlSafe(themedContent));
		this.updateEditorContent(element, [themedContent]);
		const themeAppliedFroalaElements = ['.fr-box', '.fr-toolbar', '.fr-popup', '.fr-tooltip'];
		const currentTheme = this.froalaTheme;
		const previousTheme = currentTheme === FROALA_THEME_MAP.dark ? FROALA_THEME_MAP.light : FROALA_THEME_MAP.dark;
		themeAppliedFroalaElements.forEach((element) => {
			let froalaElements = document.querySelectorAll(element);
			froalaElements?.forEach?.((froalaElement) => {
				froalaElement.classList.remove(`${previousTheme}-theme`);
				froalaElement.classList.add(`${currentTheme}-theme`);
			});
		});
		/**
		 * TODO: Not able to refresh toolbar color dropdown values unless we destroy froala
		 * As this scenario is very rare leaving it as is.
		 */
		this.setFroalaThemeOptions(this.editor.opts);
	}

	@action
	registerCodeInsert() {
		// eslint-disable-next-line
		this.froalaEditor.DefineIconTemplate('code', svgJar.compute(['code'], {
			width: 15,
			height: 15
		}).string);
		// eslint-disable-next-line
		this.froalaEditor.DefineIcon('codeInsert', {
			template: 'code'
		});
		// eslint-disable-next-line
		this.froalaEditor.RegisterCommand('codeInsert', {
			title: this.intl.t('fs.form.froala.insert_code'),
			icon: 'codeInsert',
			focus: false,
			undo: false,
			refreshAfterCallback: true,
			callback: () => {
				this.openCodeSnippet();
			}
		});
	}

	@action
	insertCannedResponseIntoEditor(selectedCannedResponse) {
		// Since attachments in the selected canned response needs to be handled separately and outside the editor,
		// passing it back to the caller to handle both the text insertion part + attachments listing part
		const customEventsArray = this.options.customEventsArray || [];
		// To prevent automatic scrolling issue, trailing newline (\n) is removed from the content before inserting it into the editor.
		let contentHtml = selectedCannedResponse?.data?.contentHtml;
		if(contentHtml) {
			selectedCannedResponse.data.contentHtml = trimNewlineAtEnd(contentHtml);
		}
		for (let i = 0; i < customEventsArray.length; i++) {
			let eventObject = customEventsArray[i];
			if (eventObject.event === 'insertCannedResponse') {
				eventObject.callback &&
					eventObject.callback(this, selectedCannedResponse?.data);
				break;
			}
		}

		this.cannedResponseModal = false;
	}

	@action
	registerInsertCannedResponse() {
		this.froalaEditor.DefineIconTemplate('cannedResponseTemplate',
			svgJar.compute(['canned-response'], { width: 15, height: 15 }).string
		);

		this.froalaEditor.DefineIcon('cannedResponseIcon',
			{ template: 'cannedResponseTemplate' }
		);

		this.froalaEditor.RegisterCommand('insertCannedResponse', {
			title: this.intl.t('fs.form.froala.insert_canned_response'),
			icon: 'cannedResponseIcon',
			focus: false,
			undo: false,
			refreshAfterCallback: true,
			callback: () => {
				this.openCannedResponse();
			}
		});
	}

	/**
	 * This action is used to do force disable froala editor
	 * @param {boolean} disable
	 */
	@action
	setForceDisableFroalaEditor(disable) {
		this.disableFroalaEditor = disable;
	}

	registerWritingAssistant() {
		this.froalaEditor.DefineIconTemplate('freddyWritingtAssistTemplate',
			svgJar.compute(['freddy'], { width: 15, height: 15 }).string
		);

		this.froalaEditor.DefineIcon('freddyWritingAssistIcon',
			{ template: 'freddyWritingtAssistTemplate' }
		);

		this.froalaEditor.RegisterCommand('writing-assistant', {
			title: this.intl.t('fs.freddy_editor_copilot.writing_assistant.freddy_writing_assistant'),
			icon: 'freddyWritingAssistIcon',
			refreshAfterCallback: true,
		});
	}

}

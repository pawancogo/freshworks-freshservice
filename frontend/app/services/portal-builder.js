import Service from '@ember/service';

import { inject as service } from '@ember/service';

import { task } from 'ember-concurrency';
import recast from 'ember-template-recast';

import { set, get } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { typeOf } from '@ember/utils';

import { INIT_UNSAVED_CHANGES } from 'freshservice/constants/portal-designer';
import { uuid } from 'freshservice/helpers/uuid';
import { deepCloneNestedObject, jsonStringify } from 'freshservice/utils/common';
import { findTranslation } from 'freshservice/helpers/find-translation';
import PAGE_SWITCHER_SECTIONS from 'freshservice/constants/portal-designer/pages';

class Selection {
	@tracked data;

	constructor() {
		this.addMessageEventListener();
	}

	get ariaAttributes() {
		return this.data.ariaAttributes;
	}

	get elementProperties(){
		return this.data.elementProperties;
	}

	get defaultCards() {
		return this.data.defaultCards;
	}

	get(key) {
		return get(this.data, key)
	}

	set(key, value) {
		if (typeOf(value) === 'array') {
			this.get(key).set('[]', value);
			return;
		}

		set(this.data, key, value);
	}

	addMessageEventListener() {
		window.addEventListener('message', ({ data }) => {
			if (data.action !== 'setSelectionProperty') return;

			const { property, value } = data;
			this.set(property, value);
		})
	}
}

class PortalVariables{
	currentLocale;
	newDesignerCardTranslations={};

	get(key) {
		return get(this, key)
	}

	set(key, value) {
		set(this, key, value);
	}
}

export default class RequesterPortalBuilderService extends Service {
  @service("portal-designer-translations") portalDesignerTranslations;
	@service store;
	@service intl;
	@service flashMessages;

	@tracked selection = new Selection();
	portalVariables = new PortalVariables();
	headerAST = null;
	homeAST = null;
	footerAST = null;
	portal = null;
	currentModel = null;
	updateEditorComponentName = null;
	unsavedChanges = null;
	astError = null;
	isUnloadFromSwitcher;
	@tracked  showAPIV1DeprecatedModal = false;
	pageTokenTranslation = PAGE_SWITCHER_SECTIONS(this.intl).PAGE_TOKEN_TRANSLATION;

	get translations(){
		return this.customTranslations;
	}

	get selectionData() {
		return this.selection.data;
	}

	// Returns the computed style on select to initially update the sidebar
	get styleData() {
		return this.selectionData.styleData;
	}

	get selectionId() {
		return this.selectionData.id;
	}

	// Returns the name of the template in which the current selection is present
	get templateName() {
		return this.selectionData.templateName;
	}

	get modifiedPages(){
		return this.currentModel.modifiedPages.map(page => this.pageTokenTranslation[page]);
	}
	
	get stringifiedCards(){

		if(Object.keys(this.portalVariables.newDesignerCardTranslations).length){ //translation updation for cards added in footer

			this.updateNewTranslations(this.portalVariables.newDesignerCardTranslations);

			//resetting after update
			this.portalVariables.newDesignerCardTranslations={};
			this.sendToPortal({
				type: 'updateDesignerCardTranslations',
				newDesignerCardTranslations:{}
			});
		}

		let clonedCards = deepCloneNestedObject(this.selection.get('cards'));

		clonedCards = clonedCards.map(card=>{
			card.title = `{{${card.titleTranslationPath}}}`
			card.content = `{{${card.contentTranslationPath}}}`
			return card;
		})

		let stringifiedCards = jsonStringify(clonedCards);

		return stringifiedCards.replaceAll(`"{{`, `customTranslate("`).replaceAll(`}}"`, `")`);
	}

	currentPortal() {
		return document.getElementById('portal-preview-frame').contentWindow;
	}

	clearUnsavedChanges(){
		set(this, 'unsavedChanges', null);
	}

	initUnsavedChanges(){
		if(!this.unsavedChanges) {
			set(this, 'unsavedChanges', deepCloneNestedObject(INIT_UNSAVED_CHANGES));
		}
	}

	setCurrentModel(model){
		this.currentModel = model;
	}

	updateASTs() {
		this.headerAST = this.getAST(this.currentModel.header, 'header');
		this.homeAST = this.getAST(this.currentModel.portalHome, 'portal-home');
		this.footerAST = this.getAST(this.currentModel.footer, 'footer');
	}

	getAST(template, editorPage) {
		try{
			/**
			 * To Prevent parse error for partials and inline partials.
			 * For inline partials, storing the inline partial name in data-partial-name attribute.

			* Sample scenario for Partials:

				`{{#categories}} {{> opt this level=0}} {{/categories}}`
				 will be converted to the below -->
				`{{#categories}} <PARTIAL> opt this level=0 </PARTIAL> {{/categories}}`

			 * Sample scenario for Inline Partials:

				`{{#* inline "test2"}} <div>test</div> {{/inline}}`
				 will be converted to the below -->
				`<INLINE_PARTIAL data-partial-name="test2" > <div>test</div> </INLINE_PARTIAL>`
			 */

			const partialReplacedTemplate = template.replaceAll(/{{>(.*?)}}/g, '<PARTIAL>$1</PARTIAL>').replaceAll(/\{\{#\*\s+inline(.*?)\}\}(.*?)\{\{\/inline\}\}/gs, '<INLINE_PARTIAL data-partial-name=$1 > $2 </INLINE_PARTIAL>')
			return recast.parse(partialReplacedTemplate);
		}
		catch(error){
			/* eslint-disable no-console */
			console.error(error);
			set(this, 'astError', {message: error.message, page: editorPage});
		}
	}

	getASTMap(){
		return {
			home: {ast: this.homeAST, field: 'portal_home', content: 'pages'},
			header: {ast: this.headerAST, field: 'header', content: 'template'},
			footer: {ast: this.footerAST, field: 'footer', content: 'template'}
		}
	}

	resetASTError(){
		set(this, 'astError', null);
	}

	replaceToHbsPartials(string){
		/**
		 * Sample scenario for Partials:

			`{{#categories}} <PARTIAL> opt this level=0 </PARTIAL> {{/categories}}`
				will be converted to the below -->
			`{{#categories}} {{> opt this level=0}} {{/categories}}`

		 * Sample scenario for Inline Partials:

			`<INLINE_PARTIAL data-partial-name="test2" > <div>test</div> </INLINE_PARTIAL>`
				will be converted to the below -->
			`{{#* inline "test2"}} <div>test</div> {{/inline}}`
		*/

		return string.replaceAll(/<PARTIAL>(.*?)<\/PARTIAL>/g, '{{>$1}}').replaceAll(/<INLINE_PARTIAL data-partial-name=(.*?) > (.*?) <\/INLINE_PARTIAL>/gs, '{{#* inline $1}} $2 {{/inline}}');
	}

	updateModel(page = 'home') {
		this.refreshAST(page);
		this.initUnsavedChanges();
		const ast = this.getASTMap()[page]['ast']
		const ast_recast = this.replaceToHbsPartials(recast.print(ast))
		let contentValue = this.getASTMap()[page]['content']
		set(this.unsavedChanges, `content.${contentValue}.${this.getASTMap()[page]['field']}`, ast_recast);
	}

	/* TODO: Find a permanent solution for the issue with consecutive AST updates in ember-template-recast package
	 * Consecutive AST updates fail in the ember-template-recast package
	 * e.g. Adding a custom section and then updating the bg color immediately
	 * Currently the issue has been fixed temporarily by refreshing the AST - printing the AST and then parsing it
	 */
	refreshAST(page='home'){
		let pageTemplate = this.replaceToHbsPartials(recast.print(this.getASTMap()[page]['ast']))
		this[`${page}AST`] = this.getAST(pageTemplate, 'portal-home');
	}

	toggleAPIV1DeprecatedModal(show) {
		this.showAPIV1DeprecatedModal = show;
	}

	saveDraft(){
		this.postDraft({ content: this.unsavedChanges.content });
		this.clearUnsavedChanges();
	}

	postDraft(body){
		body['portal_id'] = this.currentModel.portal_id;
		let version = this.store.createRecord('portal-version', { portal_id: this.currentModel.portal_id});
		version.postDraft(body).then(response => {
			this.currentModel.setProperties({
				draft: true,
				updated_at: response['portal_version'].updated_at,
				published_by: response['portal_version'].published_by,
				content: response['portal_version'].content,
				modifiedPages: response['portal_version'].modified_pages
			})
			this.flashMessages.success(this.intl.t('portal_designer.portal_saved'));
		}).catch((err) => {
			if (err?.errors[0]?.api_v1_deprecated) {
				this.toggleAPIV1DeprecatedModal(true);
			}
		})
	}

	updatePreferences(key, value) {
		this.initUnsavedChanges();
		set(this.unsavedChanges, `content.template.preferences.${key}`, value);
		this.setCssVariable(key, value);
	}

	updatePortalDetails({ key, value }){
		this.initUnsavedChanges();
		set(this.unsavedChanges, `content.portal.${key}`, value);
	}

	updateTranslations(key, value) {
		this.initUnsavedChanges();
		set(this.unsavedChanges, `content.translations.${key}`, value);
	}

	setCssVariable(key, value) {
		this.sendToPortal({
			type: 'setCssVariable',
			key: `--${key}`,
			value
		})
	}

	update(ast, elementId, html, params) {
		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, { html: html, ...params });
		});
		this.updateModel();
	}

	updateHTML(template, elementId, html) {
		const ast = this[`${template}AST`];
		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, { html });
		});
		this.updateModel(template);
	}

	addNode(ast, elementId, html) {
		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, {
				callback: this.addNodeCallback,
				html
			});
		});
		this.updateModel();
	}

	cloneNode(ast, elementId) {
		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, {
				callback: this.cloneNodeCallback.bind(this),
				ceId: elementId
			});
		});
		this.updateModel();
	}

	addWidget(ast, elementId, html, elementType, widgetAST){
		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, {
				callback: this.addWidgetCallback.bind(this),
				html,
				elementType,
				widgetAST
			});
		});
		this.updateModel();
	}

	moveWidget(ast, elementId, params){
		//*Move is done by removing the widget from its current position and adding it into another position (reusing addWidget)

		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, {
				callback: this.moveWidgetCallback.bind(this),
				...params
			});
		});
		//*Not invoking updateModel here as it will be invoked in addWidget
	}

	replaceNode(ast, elementId, html) {
		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, {
				callback: this.replaceNodeCallback,
				html
			});
		});
		this.updateModel();
	}

	removeNode(ast, elementId) {
		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, {
				callback: this.removeNodeCallback
			});
		});
		this.updateModel();
	}

	moveSectionNode(ast, elementId, params) {
		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, {
				callback: this.moveSectionNodeCallback.bind(this),
				...params
			});
		});
		this.updateModel();
	}

	updateAttribute(template, elementId, attribute, value) {
		const ast = this[`${template}AST`];

		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, {
				callback: this.updateAttributeCallback,
				attribute,
				value
			});
		});
		this.updateModel(template);
	}

	updateAttributeCallback(nodeArray, targetNodeIndex, { attribute, value }) {
		const node = nodeArray[targetNodeIndex];

		if (node.type === 'MustacheStatement') {
			node.hash.pairs.find(pair => pair.key === attribute).value = recast.builders.string(value);
		} else {
			const attr = node.attributes.find(attr => attr.name === attribute);
			if (!attr) {
				node.attributes.push(recast.builders.attr(attribute, recast.builders.text(value)));
			} else {
				attr.value = recast.builders.text(value);
			}
		}
	}

	updateStyle({ template, elementId, propertyName, value, attrName, iteration } ) {
		/* Replacing the double quotes in the url() argument string with single quotes
			 because ember-template-recast doesn't print the template correctly when double quotes are used*/
		value = value.replaceAll('"', "'");

		const ast = this[`${template}AST`];
		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, {
				callback: this.updateStyleCallback.bind(this),
				propertyName,
				value
			}, attrName, iteration);
		});
		this.updateModel(template);
	}
	updateStyleAttribute(targetNode, propertyName, value){
		let styleAttr = targetNode && targetNode.find(attr => attr.name === 'style');
		if (!styleAttr) {
			targetNode.push(recast.builders.attr('style', recast.builders.text(`${propertyName}: ${value};`)));
		}else if(styleAttr && styleAttr.isValueless){
			targetNode.pop(styleAttr);
			targetNode.push(recast.builders.attr('style', recast.builders.text(`${propertyName}: ${value};`)));
		} else {
			styleAttr.value = recast.builders.text(this.getStyleText(styleAttr.value.chars, propertyName, value));
		}
	}

	updateStyleHash(targetNode, propertyName, value){
		let styleAttr = targetNode && targetNode.find(hash => hash.key === 'style');
		if (!styleAttr) {
			targetNode.push(recast.builders.pair('style', recast.builders.string(`${propertyName}: ${value};`)));
		} else {
			styleAttr.value = recast.builders.string(this.getStyleText(styleAttr.value.value, propertyName, value));
		}
	}

	updateStyleCallback(nodeArray, targetNodeIndex, { propertyName, value }) {
		if(nodeArray[targetNodeIndex].attributes){
			this.updateStyleAttribute(nodeArray[targetNodeIndex].attributes, propertyName, value);
		}else {
			this.updateStyleHash(nodeArray[targetNodeIndex].hash.pairs, propertyName, value);
		}
	}

	// TODO: Check if style update should be handled differently
	getStyleText(oldValue, propertyName, value) {
		/*
		The following regex helps extract a style declaration from the style attribute.
		(^|;)           --> preceding separator - start of the string or semicolon
		\\s*            --> zero or more spaces following the preceding separator
		${propertyName} --> name of the property
		\\s*            --> zero or more spaces following the property name
		:               --> semicolon that separates the property name and its value
		[\\s\\S]*?      --> any css value
		;               --> end of declaration

		TODO: identify the allowed style declaration patterns and update the regex accordingly
		e.g. single style declaration without the separating semicolon
		 */
		const styleSubstringRegex = new RegExp(`(^|;)\\s*${propertyName}\\s*:[\\s\\S]*?;`);

		// declaration --> matching declaration, prefix --> preceding separator
		let [ declaration, prefix ] = oldValue.match(styleSubstringRegex) || [];

		if (declaration) {
			oldValue = oldValue.replace(declaration, prefix).trim();
		}

		oldValue = oldValue.trim();
		if (oldValue.length) {
			oldValue += oldValue.endsWith(';') ? ' ' : '; ';
		}
		return `${oldValue}${propertyName}: ${value};`;
	}

	loopThroughASTNode(nodeArray, nodeIndex, elementId, updateData, attrName, iteration = 1) {
		const node = nodeArray[nodeIndex];
		const isTargetNode = this.isTargetNode(node, elementId, attrName);

		if (isTargetNode) {
			if (updateData.html)
				updateData.html = this.getProcessedHTML(updateData.html);

			if (updateData.callback)
				updateData.callback(nodeArray, nodeIndex, updateData);
			else
				nodeArray[nodeIndex] = recast.parse(updateData.html).body[0];
			return true;
		} else {
			if (node.children) {
				for(let i=0; i<node.children.length; i++){
					let isTargetNodeFound = this.loopThroughASTNode(node.children, i, elementId, updateData, attrName, iteration);
					if(isTargetNodeFound){
						iteration -= 1;
						if(iteration === 0)
							return true; //* returning here to stop the recursion
						else
							break;
					}
				}
			}
			if (node.program && node.program.body) {
				node.program.body.forEach((childNode, i) => {
					this.loopThroughASTNode(node.program.body, i, elementId, updateData, attrName, iteration);
				});
			}
		}
	}

	getProcessedHTML(html) {
		/* Remove the elements with the attribute data-ce-ignore */
		const clonedDocument = new DOMParser().parseFromString(html.trim(), 'text/html');
		clonedDocument.querySelectorAll('[data-ce-ignore], .transparent-overlay').forEach(element => element.remove());
		clonedDocument.querySelectorAll('[data-ce-type="text"]').forEach(element => element.style.removeProperty('visibility'));
		return clonedDocument.head.innerHTML + clonedDocument.body.innerHTML;
	}

	isTargetNode(node, attrValue, attrName='data-ce-id') {
		if(node.attributes){
			return node.attributes.find(attr => {
				return attr.name === attrName &&
					(attr.value.chars === attrValue || (attr.value.chars && attr.value.chars.includes(attrValue)) ||
					(attr.value.parts && attr.value.parts.find(part => { return part.chars && part.chars.trim() === attrValue})));
			}) !== undefined;
		}else{
			return node.hash && node.hash.pairs.findIndex(
					h => h.value.value === attrValue && h.key == attrName) >= 0;
		}
	}

	getTargetAttribute(node, attributeName){
		if(!node.attributes) return false;
		return node.attributes.find(attribute=>attribute.name===attributeName);
	}

	addNodeCallback(nodeArray, targetNodeIndex, { html }) {
		nodeArray.splice(targetNodeIndex+1, 0, recast.parse(html).body[0]);
	}

	removeNodeCallback(nodeArray, targetNodeIndex) {
		nodeArray.splice(targetNodeIndex, 1);
	}

	/**
	 * @function CloneCustomTranslations
	 * This copies the existing translation of the orignal node to the cloned node and updated the customTranslations
	 * @param {String} oldCeTranslation Value of data-ce-translation attr of the original node
	 * @param {String} newCeTranslation Value of data-ce-translation attr of the cloned node
	 */
	cloneCustomTranslations(oldCeTranslation, newCeTranslation){
		let customTranslations = this.portalDesignerTranslations.customTranslations;
		/* eslint-disable no-unused-vars */
		for(let locale in customTranslations){
			let translation = findTranslation([oldCeTranslation, locale], {translations: customTranslations})
			if(translation === "" || translation){
				this.portalDesignerTranslations.updateTranslation(`${locale}.${newCeTranslation}`, translation);
			}
		}
	}
	/**
	 * @function cloneASTNodes This is a recursive function that recrusively iterates and clone the node and all its child nodes
	 * @param {ASTNode} node
	 * @returns {ASTNode} Deeply cloned AST node is returned
	 */
	cloneASTNodes(node){
		/**
		 * @description
		 * Finds the data-ce-id attribute and modifies it with a newly generated unique id
		 * Finds the data-ce-translation attribute and modifies it with a newly generated unique id
		 * If handlebars helper (customTranslate) has already been used in the text node, this method will just modify the param to the helper alone with new data-ce-translation, as this might contain placeholders hash (in case of text widget) as other params which we dont want to modify.
		 * If text node just contains a translated text then this method will build a customTranslate helper statement passing the value of newly created data-ce-translation attribute as its param
		 * Copies all the translations mapped to the value of old data-ce-translation attribute to the value of newly created data-ce-translation attribute
		 */
		let ceIdAttr = this.getTargetAttribute(node, "data-ce-id");
		if(ceIdAttr) ceIdAttr.value.chars = uuid()
		let ceTranslationAttr = this.getTargetAttribute(node, 'data-ce-translation');
		if(ceTranslationAttr){ //* No need to iterate its childrens and its a text node
			//*Assuming every ceTranslationAttr will contain uuid at end, say "some_name_{{uuid}}"
			let oldCeTranslation = ceTranslationAttr.value.chars;
			let newCeTranslation = `${ceTranslationAttr.value.chars.split('_').slice(0,-1).join('_')}_${uuid()}`;
			ceTranslationAttr.value.chars = newCeTranslation;

			if(node.children && node.children.length && node.children[0].type==="MustacheStatement"){
				node.children[0].params[0].value = newCeTranslation;
			}
			else{
				node.children = [recast.builders.mustache(recast.builders.path('customTranslate'), [recast.builders.string(newCeTranslation)])];
			}

			this.cloneCustomTranslations(oldCeTranslation, newCeTranslation); //*find and map old translations to newCeTranslation
		}
		else if(node.children && node.children.length){
			node.children.forEach(child => this.cloneASTNodes(child));
		}

		return node;
	}
	/**
	 * @function cloneNodeCallback
	 * Clones a AST node by changing the unique attribute data-ce-id and copying exting attributes and translations
	 * Updates the translation present in portal
	 * The cloned AST node is sent back to the portal which compiles the hbs and inserts it next to the original node
	 * @param {*} nodeArr -  Array in which the node to be cloned is present
	 * @param {*} targetChildIndex - Array index of the node to be cloned
	 * @param {*} params - Contains the unique id of the node that is cloned
	 */
	cloneNodeCallback(nodeArr, targetChildIndex, params){
		let clonedNode = deepCloneNestedObject(nodeArr[targetChildIndex]);
		this.cloneASTNodes(clonedNode); //* clones nodes and its translations
		nodeArr.splice(targetChildIndex+1, 0, clonedNode); //*Adding cloned node next to original node
		this.updateIframeTranslations(); //* updating portal (iframe) translations
		this.sendToPortal({
			type: 'cloneSection',
			originalSectionCeId: params.ceId,
			clonedSection: recast.print(clonedNode)
		})
	}

	updateCeTranslationAST(node){
		let ceTranslationAttr = this.getTargetAttribute(node, 'data-ce-translation');
		if(ceTranslationAttr){
			let translationPath = ceTranslationAttr.value.chars;
			if(node.children && node.children.length && node.children[0].type==="TextNode"){
				this.portalDesignerTranslations.updatePrimaryTranslation(translationPath, node.children[0].chars);
			}
			node.children = [recast.builders.mustache(recast.builders.path('customTranslate'), [recast.builders.string(translationPath)])];
		}
		else if(node.children && node.children.length){
			node.children.forEach(child => this.updateCeTranslationAST(child));
		}

		return node;
	}

	addWidgetCallback(nodeArr, targetChildIndex, params){
		let widgetAST = params.widgetAST;

		if(!params.widgetAST){ //not moveWidget
			widgetAST = recast.parse(params.html).body[0];
			this.updateCeTranslationAST(widgetAST);
		}

		if(params.elementType==='column'){
			Array.isArray(nodeArr[targetChildIndex].children) && nodeArr[targetChildIndex].children.push(deepCloneNestedObject(widgetAST));
		}
		else{ //nextElementSibling -> have to add before
			nodeArr.splice(targetChildIndex, 0, deepCloneNestedObject(widgetAST));
		}
	}

	moveWidgetCallback(nodeArr, targetChildIndex, params){
		const widgetAST = nodeArr.splice(targetChildIndex, 1)[0];
		const ast = this[`${params.template}AST`];

		let ceId = params.columnCeId;
		let type = 'column';
		if(params.nextSiblingCeId){
			ceId = params.nextSiblingCeId;
			type = 'nextSibling';
		}

		this.addWidget(ast, ceId, null, type, widgetAST);
	}

	moveSectionNodeCallback(nodeArray, targetNodeIndex, params) {
		const {movement} = params;
		if(movement==='up'){
			let node=targetNodeIndex-1;
			for(node; node>0; node--){
				if(this.isTargetNode(nodeArray[node], 'section', 'data-ce-type')) break;
			}
			nodeArray.splice(node, 0, nodeArray.splice(targetNodeIndex, 1)[0]);
		}
		else{
			let node=targetNodeIndex+1;
			for(node; node<nodeArray.length;node++){
				if(this.isTargetNode(nodeArray[node], 'section', 'data-ce-type')) break;
			}
			nodeArray.splice(node, 0, nodeArray.splice(targetNodeIndex,1)[0])
		}
	}

	replaceNodeCallback(nodeArray, targetNodeIndex, { html }){
		nodeArray.splice(targetNodeIndex, 1, recast.parse(html).body[0]);
	}

	sendToPortal(message) {
		this.currentPortal().postMessage(message);
	}

	updateCeTextAST(nodeArr, targetChildIndex, params){
		let hash=[];
		let {placeholderMappings, translationPath} = params;
		/* eslint-disable no-unused-vars */
		for(let key in placeholderMappings){
			hash.push(recast.builders.pair(key, recast.builders.path(placeholderMappings[key])))
		}
		nodeArr[targetChildIndex].children = [recast.builders.mustache(recast.builders.path('customTranslate'), [recast.builders.string(translationPath)], recast.builders.hash(hash))];
	}

	removeStyleAttribute(template, elementId){
		const ast = this[`${template}AST`];

		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, {
				callback: this.removeStyleAttributeCallback
			});
		});
		this.updateModel(template);
	}

	removeStyleAttributeCallback(nodeArray, targetNodeIndex){
		let attributes = nodeArray[targetNodeIndex].attributes;
		let styleAttr = attributes && attributes.find(attr => attr.name === 'style');
		styleAttr && attributes.pop(styleAttr);
	}

	replaceAttributeValue({ template, elementId, attributeName, oldValue, newValue }){
		const ast = this[`${template}AST`];
		ast.body.forEach((node, nodeIndex) => {
			this.loopThroughASTNode(ast.body, nodeIndex, elementId, {
				callback: this.replaceAttributeValueCallback,
				attributeName: attributeName,
				oldValue: oldValue,
				newValue: newValue
			});
		});
		this.updateModel(template);
	}

	replaceAttributeValueCallback(nodeArray, targetNodeIndex,{ attributeName, oldValue, newValue }){
		const node = nodeArray[targetNodeIndex];
		const attr = node.attributes.find(attr => attr.name === attributeName);
		if(attr.value && attr.value.chars){
			attr.value.chars = attr.value.chars.replace(oldValue, newValue)
		}
	}

	updateOrAppendHTML(elementId, html, template = 'footer') {
		const ast = this[`${template}AST`];
		const isASTUpdated = ast.body.some((node, nodeIndex) => {
			return this.loopThroughASTNode(ast.body, nodeIndex, elementId, { html });
		});

		if (!isASTUpdated) {
			ast.body.push(recast.parse(html.trim()).body[0]);
		}

		this.updateModel(template);
	}

	updateNewTranslations(newTranslations){
		let locale = this.portalVariables.currentLocale;
		for(let key in newTranslations){
			this.portalDesignerTranslations.updateTranslation(`${locale}.${key}`, newTranslations[key]);
		}
		this.updateIframeTranslations();
	}

	updateIframeTranslations(){
		//* updating portal (iframe) translations
		this.sendToPortal({
			type: 'updateCustomTranslations',
			customTranslations: this.portalDesignerTranslations.customTranslations
		})
	}

	publishPortalSettings() {
		this.messagePort?.postMessage({ 
      action: 'publishSettings',
      payload: { portalId: this.currentModel.portal_id, focusSelector: '#portal-settings-tab' }
    });
	}

	deletePortalSettings() {
		this.messagePort?.postMessage({ 
      action: 'deletePortal',
      payload: { portalId: this.currentModel.portal_id }
    });
	}

	openReviewSlider(actionName) {
		let payload = { portalId: this.currentModel.portal_id, actionName };
		const portalSettingsIsDirty = window.versionOptionsInstance.portalSettingsIsDirty === true;
		const hasUnpublishedChanges = this.modifiedPages.length > 0;
		if(actionName === 'publishAll' && !portalSettingsIsDirty && hasUnpublishedChanges) {
			payload.actionName = 'publishCustomization'
		}

		if (actionName === 'publishAll' && portalSettingsIsDirty && !hasUnpublishedChanges) {
			payload.actionName = 'publishSettings';
		}

		if (['publishAll', 'publishSettings'].includes(actionName)) {
			payload.selector =  portalSettingsIsDirty && '#portal-settings-tab';
		}

		this.messagePort?.postMessage({ 
      action: 'openReviewSlider',
      payload
    });
	}

	listenToMessages() {
		this.messagePort.onmessage = (e) => {
			const actionObj = e.data?.payload;
			if (!actionObj) {
				return;
			}
			const { action , data } = actionObj;
			switch(action) {
				case 'publishCustomisation--from-react':
					this.publishPortal.perform();
					break;
				case 'publishSettingsSuccess--from-react': {
					let newName = data.generalSettings.portalName;
					this.currentModel.portal.name = newName;
					this.currentModel.notifyPropertyChange('portal');
					document.querySelector('[data-test-id="portal-name"]', newName) // To update the breadcrumb;
				}
			}

		}
	}

	// reuse from publish component
	@task(function* () {
		const tempTitle = new Date().toLocaleString();
		let version = this.store.createRecord('portal-version', {});
		const response = yield version.publish({ title: tempTitle, description: tempTitle, portal_id: this.currentModel.portal_id})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('portal_designer.no_current_editing_version'));
			});
		this.currentModel.setProperties({
			draft: false,
			updated_at: response['portal_version'].updated_at,
			published_by: response['portal_version'].published_by,
			modifiedPages: response['portal_version'].modified_pages,
			portal: response['portal_version'].portal
		});
		this.flashMessages.success(this.intl.t('portal_designer.portal_published'));
	}).drop() publishPortal;
}

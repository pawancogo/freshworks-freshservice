import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { PORTAL_HOME_DESIGNER_URL } from 'freshservice/constants/portal-designer';
export default class BuilderActions extends Component {
	@service('portal-builder') builder;

	@action
	addSection(data) {
		this.builder.addNode(this.builder.homeAST, data.ceData.id, data.htmlString);
	}

	@action
	cloneSection(data){
		this.builder.cloneNode(this.builder.homeAST, data.ceData.id);
	}

	@action
	addWidget(data){
		let ceId = data.columnCeId;
		let type = 'column';
		if(data.nextSiblingCeId){
			ceId = data.nextSiblingCeId;
			type = 'nextSibling';
		}
		this.builder.addWidget(this.builder.homeAST, ceId, data.html, type);
	}

	@action
	moveWidget(data){
		this.builder.moveWidget(this.builder.homeAST, data.ceId, data);
	}

	@action
	removeNode(data) {
		this.builder.removeNode(this.builder.homeAST, data.ceData.id);
	}

	@action
	moveSection(data){
		this.builder.moveSectionNode(this.builder.homeAST, data.ceData.id,{movement:data.movement});
	}

	@action
	replaceSectionLayout(data){
		this.builder.replaceNode(this.builder.homeAST, data.ceData.id, data.htmlString);
	}

	//?need to check if this is needed
	@action
	updateHTML({ceData, html}) {
		this.builder.updateHTML(ceData.templateName, ceData.id, html);
	}

	//?need to check if this is needed
	@action
	updateOrAppendHTML({ ceId, html, newTranslations }) {
		if(newTranslations) this.builder.updateNewTranslations(newTranslations);
		this.builder.updateOrAppendHTML(ceId, html);
	}

	/* @action
	updateStyle({ ceId, value}){
		this.builder.updateStyle({
			template:  'home',
			elementId: ceId ,
			propertyName: 'height',
			value: value
		})
	} */

	@action
	resetIframe(){
		//Below condition is to whitelist page-switcher triggered unload events (say switch to "Home page deisgner" page)
		if(this.builder.isUnloadFromSwitcher){
			this.builder.isUnloadFromSwitcher=false;
			return;
		}
		let portalId = this.builder.currentModel.portal_id;
		document.getElementById("portal-preview-frame").src = `${PORTAL_HOME_DESIGNER_URL}&fonts=true&portal_id=${portalId}`;
	}

	@action
	updateNewTranslations({newTranslations}){
		this.builder.updateNewTranslations(newTranslations);
	}

	@action
	updatePortalVariables({data}){
		/* eslint-disable no-unused-vars */
		for(let key in data){
			this.builder.portalVariables.set(key, data[key]);
		}
	}
}

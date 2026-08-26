import EditParentComponent from 'freshservice/Class/portal-designer-edit-base';

import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { URL_REGEX } from 'freshservice/constants/app-constants';
import { HIDE_AND_SHOW_DISPLAY_VALUE, HEADER_ELEMENTS, MAPPING_PORTAL_KEYS, PORTAL_HOME_URL } from 'freshservice/constants/portal-designer';

export default class HeaderComponent extends EditParentComponent {
	@service intl;

	@tracked logoIsChecked = this._logoIsChecked();
	@tracked companyNameIsChecked = this._nameIsChecked();
	@tracked phoneNumberIsChecked = this._numberIsChecked();
	@tracked logoUrl = this._logoUrl();
	@tracked hasError = false;
	
	companyName = this.portalProps.company_name.value;
	phoneNumber = this._phoneNumber();
	linkBackUrl = this._linkBackUrl();

	displayValue = HIDE_AND_SHOW_DISPLAY_VALUE

	get portalProps() {
		return this.builder.selectionData.elementProperties;
	}

	_logoIsChecked(){
		return this.portalProps.logo.style.display != this.displayValue.none;
	}

	_nameIsChecked(){
		return this.portalProps.company_name.style.display != this.displayValue.none;
	}

	_numberIsChecked(){
		return this.portalProps.phone_number.style.display != this.displayValue.none && Boolean(this.phoneNumber);
	}

	_phoneNumber(){
		return (this.portalProps.phone_number.value || '').trim();
	}

	_linkBackUrl(){
		return this.portalProps.logo.linkback_url.replace(PORTAL_HOME_URL, '');
	}

	_logoUrl() {
		return `url("${this.portalProps.logo.url}")`
	}


	@action
	onClick(event) {
		let attrValue = (event.currentTarget.ariaPressed === 'true') ? this.displayValue.none : this.displayValue.block;
		let className = event.currentTarget.className;

		this.builder.updateStyle({
			template: this.builder.selectionData.templateName,
			elementId: className,
			propertyName: 'display',
			attrName: 'class',
			value: attrValue,
			iteration: MAPPING_PORTAL_KEYS[className].iteration
		});

		this.builder.sendToPortal({
			type: 'updateAttributeWithClass',
			className: className,
			attrName: 'style',
			attrValue: 'display: ' + attrValue
		});

		this.toggleElement(className);
	}

	@action
	onUploadSuccess(url) {

		this.logoUrl = `url("${url}")`;

		this.builder.sendToPortal({
			type: 'updateAttributeWithClass',
			className: HEADER_ELEMENTS[0],
			attrName: 'src',
			attrValue: url
		});

		this.builder.updatePortalDetails({
			key: MAPPING_PORTAL_KEYS[HEADER_ELEMENTS[0]].name,
			value: url
		});

	}

	@action 
	updateLinkBackUrl(object, property, link){
		this.hasError = !this.validateUrl(link);
		this.builder.currentModel.hasError = this.hasError;
		if(this.validateUrl(link)){
			this.builder.sendToPortal({
				type: 'updateAttributeWithClass',
				className: HEADER_ELEMENTS[2],
				attrName: 'href',
				attrValue: event.currentTarget.value
			});

			this.builder.updatePortalDetails({
				key: MAPPING_PORTAL_KEYS[HEADER_ELEMENTS[2]].name,
				value: event.currentTarget.value
			});

		}
	}

	toggleElement(className){
		switch (className) {
			case HEADER_ELEMENTS[0]:
				this.logoIsChecked = !this.logoIsChecked;
				break;
			case HEADER_ELEMENTS[1]:
				this.companyNameIsChecked = !this.companyNameIsChecked;
				break;
			case HEADER_ELEMENTS[3]:
				this.phoneNumberIsChecked = !this.phoneNumberIsChecked;
				break;
		}
	}

	validateUrl(link){
		return (link.length > 0 && link.match(URL_REGEX)) || link.length == 0
	}
} 
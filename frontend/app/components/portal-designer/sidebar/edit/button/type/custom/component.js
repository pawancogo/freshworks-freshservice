import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

import { toHex } from 'freshservice/utils/color-utils';
import { DEFAULT_CUSTOM_BUTTON, CUSTOM_BUTTON_PROPERTIES } from 'freshservice/constants/portal-designer'

import { removePixel } from 'freshservice/utils/portal-designer';

export default class TypeComponent extends Component {
	@service ('portal-builder') builder;
	@service intl;

	selection = this.builder.selection;

	defaultCustomButton = DEFAULT_CUSTOM_BUTTON
	removePixel = removePixel

  fontMinSize = this.defaultCustomButton['fontMinSize'];
	borderMinRadius = this.defaultCustomButton['borderMinSize'];

	@tracked fontColor = this._fontColor();
	@tracked borderColor = this._borderColor();
	@tracked fillColor = this._fillColor();
	

  get fontSize(){
    var fontSize = this.customProperties.fontSize;
    return (fontSize && this.removePixel(fontSize) ) || this.defaultCustomButton['fontSize'];
  }

  get borderRadius(){
    var borderRadius = this.customProperties.borderRadius;
    return ( borderRadius && this.removePixel(borderRadius) ) || this.defaultCustomButton['borderRadius'];
  }

	_fontColor(){
		var fontColor = this.customProperties.fontColor;
		return (fontColor && toHex(fontColor)) || this.defaultCustomButton['fontColor'];
	}

	_fillColor(){
		var fillColor = this.customProperties.fillColor;
		return (fillColor &&  toHex(fillColor)) || this.defaultCustomButton['fillColor']
	}

	_borderColor(){
		var borderColor = this.customProperties.borderColor;
		return (borderColor && toHex(borderColor)) || this.defaultCustomButton['borderColor'];
	}

	get customProperties(){
		return this.selection.get('elementProperties.customButtonProperties');
	}

	@action
	onUpdate(propertyName, numericValue){
		this.builder.sendToPortal({
			type: 'styleUpdate',
			ceId: this.builder.selectionData.childIds[0],
			propertyName: propertyName,
			value: numericValue + 'px'
		});
		this.builder.updateStyle({
			template: this.builder.templateName,
			elementId: this.builder.selectionData.childIds[0],
			propertyName: propertyName,
			value: numericValue + 'px'
		});
	}

	@action
	onCustomChange(name, event){

		switch (name) {

			case  CUSTOM_BUTTON_PROPERTIES.fontColor.name:
				this.fontColor = event.target.value;
				this.builder.updateStyle({
					template:  this.builder.templateName,
					elementId: this.builder.selectionData.childIds[0],
					propertyName:  CUSTOM_BUTTON_PROPERTIES.fontColor.propertyName,
					value: this.fontColor
				});
				break;

			case CUSTOM_BUTTON_PROPERTIES.fillColor.name:
				this.fillColor = event.target.value;
				this.builder.updateStyle({
					template:  this.builder.templateName,
					elementId: this.builder.selectionData.childIds[0],
					propertyName:  CUSTOM_BUTTON_PROPERTIES.fillColor.propertyName,
					value: this.fillColor
				});
				break;

			case CUSTOM_BUTTON_PROPERTIES.borderColor.name:
				this.borderColor = event.target.value;
				this.builder.updateStyle({
					template:  this.builder.templateName,
					elementId: this.builder.selectionData.childIds[0] ,
					propertyName: CUSTOM_BUTTON_PROPERTIES.borderColor.propertyName,
					value: this.borderColor
				});
				break;
		}
	}

	@action
	onCustomInput(name, event){

		switch (name) {

			case CUSTOM_BUTTON_PROPERTIES.fontColor.name:
				this.fontColor = event.target.value;
				this.onPropertyChange({
					propertyName: CUSTOM_BUTTON_PROPERTIES.fontColor.propertyName,
					propertyValue: this.fontColor
				});
				break;

			case CUSTOM_BUTTON_PROPERTIES.fillColor.name:
				this.fillColor = event.target.value;
				this.onPropertyChange({
					propertyName: CUSTOM_BUTTON_PROPERTIES.fillColor.propertyName,
					propertyValue: this.fillColor
				});
				break;

			case CUSTOM_BUTTON_PROPERTIES.borderColor.name:
				this.borderColor = event.target.value;
				this.onPropertyChange({
					propertyName: CUSTOM_BUTTON_PROPERTIES.borderColor.propertyName,
					propertyValue: this.borderColor
				});
				break;
		}

	}

	onPropertyChange({ propertyName, propertyValue }){
		this.builder.sendToPortal({
			type: 'styleUpdate',
			ceId: this.builder.selectionData.childIds[0],
			propertyName: propertyName,
			value: propertyValue
		});
	}

	@action
	updateCustomProperties(){
		this.fontColor = this._fontColor();
		this.fillColor = this._fillColor();
		this.borderColor = this._borderColor();
	}
}
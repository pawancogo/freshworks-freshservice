import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { IMAGE_SIZE_UNIT } from 'freshservice/constants/portal-designer';
export default class PortalDesignerSidebarEditImageSettingsComponent extends Component {
	@service ('portal-builder') builder;
	@tracked isLinkChecked = this.link;
	@tracked imageSize = this.size;
	@tracked altText = this.alt;
	@tracked image = this.backgroundImage;
	selection = this.builder.selection;
	image_size_unit = IMAGE_SIZE_UNIT;
	updatePropertyAST = {
		alt: value => this.builder.updateAttribute(this.builder.templateName, this.builder.selectionData.childIds[0], 'alt', value),
		link: value => this.builder.updateAttribute(this.builder.templateName, this.builder.selectionId, 'href', value),
		size: value => this.builder.updateStyle({template: this.builder.templateName, elementId: this.builder.selectionId, propertyName: 'width', value}),
		src: (value, selectionId) => this.builder.updateAttribute(this.builder.templateName, selectionId, 'src', value)
	}

	get size(){
		return this.selection.elementProperties.size && this.selection.elementProperties.size.slice(0, -2);
	}

	get link(){
		return this.selection.elementProperties.link === "#" ? "" : this.selection.elementProperties.link;
	}

	get alt(){
		return this.selection.elementProperties.alt;
	}

	get backgroundImage(){
		return this.selection.elementProperties.backgroundImage;
	}

	updateLinkInPortal(value){
		this.builder.sendToPortal({
			type: 'updateAttribute',
			ceId: this.builder.selectionId,
			attribute: 'href',
			value
		});
	}

	updateSizeInPortal(value){
		this.builder.sendToPortal({
			type: 'styleUpdate',
			ceId: this.builder.selectionId,
			propertyName: 'width',
			value: `${value}px`
		});
	}

	@action
	updateLink(){
		this.isLinkChecked = this.link;
		this.imageSize = this.size;
		this.altText = this.alt;
		this.image = this.backgroundImage;
	}

	@action
	onPropertyChange(property, value, selectionId=this.builder.selectionId){
		this.updatePropertyAST[property](value, selectionId);
	}

	@action
	toggleImageLink(event){
		this.isLinkChecked = event.target.checked;
		this.updateLinkInPortal('#');
		this.onPropertyChange('link', "#");
	}

	@action
	onAltChange(object, property, value){
		this.builder.sendToPortal({
			type: 'updateAttribute',
			ceId: this.builder.selectionId,
			childSelector: 'img',
			attribute: 'alt',
			value
		});
		this.onPropertyChange('alt', value);
	}

	@action
	onLinkChange(object, property, value){
		this.onPropertyChange('link', value);
		this.updateLinkInPortal(value);
	}

	@action
	onSizeChange(object, property, imageSize) {
		let value = parseInt(imageSize) || '';
		this.imageSize = value;
		this.updateSizeInPortal(value);
		this.onPropertyChange('size', value+"px");
	}

}

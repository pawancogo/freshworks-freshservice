import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

import { BUTTON_TYPES } from 'freshservice/constants/portal-designer'

export default class TypeComponent extends Component {
	@service ('portal-builder') builder;

	selection = this.builder.selection;
	buttonTypes = BUTTON_TYPES

	@tracked selectedType = this.selection.get('elementProperties.type');

	get selectionDataId(){
		return this.builder.selectionData.childIds[0];
	}

	@action
	onTypeChange(selected, event) {
		this.selectedType = selected;

		/* reseting the style because fontColor, fillColor and borderColor are added in inlinestyle for custom button type 
			which is not required for other types
		*/
		this.builder.sendToPortal({
			type: 'resetInlineStyle',
			ceId: this.selectionDataId
		});
		this.builder.removeStyleAttribute('home', this.selectionDataId);


		this.builder.sendToPortal({
			type: 'replaceClassAttributeValue',
			ceId: this.selectionDataId,
			oldvalue: event.selected,
			newvalue: this.selectedType
		});
		this.builder.updateAttribute('home', this.selectionDataId, 'class', this.selectedType);
	}

	@action
	updateSelectedType(){
		this.selectedType = this.selection.elementProperties.type
	}

} 

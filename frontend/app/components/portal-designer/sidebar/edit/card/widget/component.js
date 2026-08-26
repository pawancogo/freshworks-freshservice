import EditParentComponent from 'freshservice/Class/portal-designer-edit-base';

import { action } from '@ember/object';

export default class WidgetComponent extends EditParentComponent {
	@action
	onPropertyChange(property, value, { imgElementCeId } = {}) {
		switch(property) {
			case 'img':
				this.builder.updateAttribute(this.builder.templateName, imgElementCeId, 'src', value)
				break;

			case 'url':
				this.builder.updateAttribute(this.builder.templateName, this.builder.selectionId, 'href', value);
				break;

			default:
				// the default clause will be executed for aria attribute fields
				this.builder.updateAttribute(this.builder.templateName, this.builder.selectionId, property, value);
		}
	}
}

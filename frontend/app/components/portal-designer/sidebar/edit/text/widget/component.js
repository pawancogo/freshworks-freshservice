import EditParentComponent from 'freshservice/Class/portal-designer-edit-base';
import { action } from '@ember/object';

export default class PortalDesignerSidebarEditTextWidgetComponent extends EditParentComponent {
	@action
	selectSection() {
		this.builder.sendToPortal({
			type: 'selectSection',
			ceId: this.builder.selectionId
		});
	}
}

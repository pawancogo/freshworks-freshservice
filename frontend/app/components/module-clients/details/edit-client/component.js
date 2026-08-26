import Component from '@glimmer/component';
import { action } from '@ember/object';
import { set } from '@ember/object';

export default class ModuleClientsDetailsEditClientComponent extends Component {
	get showEditModal() {
		return this.args.showEditModal;
	}

	clearPortalWarning() {
		set(this.args.model, 'portal__warning', null);
	}

	// required by modal
	@action
	closeForm() {
		this.clearPortalWarning();
		this.args?.model?.rollbackAttributes();
	}

	// required by modal footer
	@action
	cancelForm() {
		this.closeForm();
		this.args?.toggleEditModal();
	}
}

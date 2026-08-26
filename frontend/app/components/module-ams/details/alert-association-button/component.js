import Component from '@glimmer/component';
import { action } from "@ember/object";

export default class ModuleAmsDetailsAlertAssociationButtonComponent extends Component {

	get isClassicUi() {
		return window.mode === 'classic-ui';
	}

	@action
	addAssociateAction() {
		if (this.args.addAssociateBtnAction) {
			this.args.addAssociateBtnAction();
		}
	}
}

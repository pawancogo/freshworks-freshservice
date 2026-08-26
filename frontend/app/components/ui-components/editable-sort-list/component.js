import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
export default class UiComponentsEditableSortListComponent extends Component {

	@service intl

	get groupName() {
		return this.args.groupName || 'default-group';
	}

	get addButtonText() {
		return this.args.addButtonText ||  this.intl.t("fs.form.button.add");
	}

	@action
	onChange(newOrder) {
		this.args.dragEndAction(newOrder);
	}
	@action
	onDeleteItem(item) {
		this.args.onDeleteItem(item);
	}
	@action
	onAddItem(item) {
		this.args.onAddItem(item);
	}
}

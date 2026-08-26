import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { SETTINGS_MAP } from 'freshservice/constants/admin/assignment-policies';

export default class BulkUpdateComponent extends Component {
	@tracked loadVal = 0;
	settingsMap = SETTINGS_MAP;

	get disableSaveBtn() {
		return this.loadVal <= 0;
	}

	@action
	onLoadInputCancel(dropdown) {
		this.loadVal = 0;
		dropdown.actions.close();
	}

	@action
	onLoadInputSubmit(dropdown) {
		this.args.onUpdate.perform(this.args.selectedRows, this.loadVal);
		dropdown.actions.close();
		this.loadVal = 0;
	}
}

import Component from '@glimmer/component';

import { inject as service } from '@ember/service';

export default class AppComponentsTcprCommonPlanningFieldsListPlanningFieldActionsComponent extends Component {
	@service intl;

	get field() {
		return this.args.field;
	}

	get fieldName() {
		return this.field.custom ? this.field.title : this.intl.t(this.field.title);
	}
}
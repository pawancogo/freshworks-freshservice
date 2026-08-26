import Component from "@glimmer/component";

import { computed } from '@ember/object';
import { inject as service } from "@ember/service";

export default class ModuleTasksListEmberTableComponentsTitleCellComponent extends Component {

	@service currentUser;

	get textSuffix() {
		return `#${this.args.row.humanDisplayId}`;
	}

	@computed('currentUser.preferences.@each')
	get isCompactView() {
		return this.currentUser.preferences['task_ui_preference'] === 'compact';
	}
}

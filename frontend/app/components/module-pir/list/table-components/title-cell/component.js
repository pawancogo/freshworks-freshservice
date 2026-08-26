import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { underscore } from '@ember/string';
import { inject as service } from '@ember/service';

export default class ModulePostIncidentReportsListTitleCell extends Component {
	@reads('args.row.constructor.modelName') module;

	@service currentUser;

	get isCompactView() {
		return (
			this.module &&
			this.currentUser.preferences[
				`${underscore(this.module)}_ui_preference`
			] === 'compact'
		);
	}
}

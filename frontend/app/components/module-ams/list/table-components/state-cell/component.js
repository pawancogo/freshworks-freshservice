import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { ALERT_STATES } from 'freshservice/constants/ams/common';
/**
 * This component is used to display status field in table
 */
export default class ModuleAmsListTableStatusCellComponent extends Component {
	@service intl;

	get status() {
		return this.intl.t(ALERT_STATES[this.args.value]);
	}
}

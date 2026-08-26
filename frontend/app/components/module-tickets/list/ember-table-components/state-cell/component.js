import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ModuleTicketsListEmberTableComponentsStateCellComponentComponent extends Component {
	@service intl;

	get title() {
		const value = this.args.value;

		return value === 'customer_responded_overdue'
			? `${this.intl.t(
					`fs.tickets.friendly_status.customer_responded_overdue`
			  )} ${this.intl.t('fs.tickets.friendly_status.overdue')}` // "Requester Responded Overdue"
			: this.intl.t(`fs.tickets.friendly_status.${value}`);
	}
}

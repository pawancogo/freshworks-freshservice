import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ModuleTicketsListEmberTableComponentsStateCellComponentComponent extends Component {
	@service intl;
	@service currentAccount;

	get isWSInSetup() {
		return this.args.value === 'draft';
	}

	get title() {
		const value = this.args.value;

		if (this.isWSInSetup) {
			return this.intl.t('fs.tickets.friendly_status.in_setup');
		}

		return this.intl.t(`fs.tickets.friendly_status.${value}`);
	}
}

import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class AdminFreddyConfigsComponent extends Component {
	@service currentAccount;
	@service intl;
	@service('freddy-configs-data') freddyConfigsData;

	constructor() {
		super(...arguments);
		this.freddyConfigsData.getAPIdata();
	}

	get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.common.freddy"),
				testId: 'freddy-title'
			}
		];
	}

}
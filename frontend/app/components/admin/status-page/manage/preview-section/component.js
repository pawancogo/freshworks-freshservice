import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { getStatusPageUrl } from 'freshservice/utils/modules/status-page/common';

export default class StatusPageManagePreviewSectionComponent extends Component {
	fullDomain;

	@service currentAccount;

	constructor() {
		super(...arguments);
		this.fullDomain = getStatusPageUrl(this.args.model, this.currentAccount);
	}
}
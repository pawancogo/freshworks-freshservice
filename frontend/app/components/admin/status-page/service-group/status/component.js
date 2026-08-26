import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

import { SERVICE_STATUS } from 'freshservice/constants/admin/status-page/common';

export default class AdminStatusPageServiceGroupServiceRowComponent extends Component {

	@service intl;

	@reads('args.model.status') status;
	@tracked statusChoices = [];

	get selectedChoice() {
		const serviceStatus = this.statusChoices.find(({ id }) => id === this.status);
		return serviceStatus || { id: -1, label: this.intl.t('fs.status_page.tickets.widget.incident.field.select_status') };
	}

	constructor() {
		super(...arguments);
		this.statusChoices = SERVICE_STATUS(this.intl);
	}

}

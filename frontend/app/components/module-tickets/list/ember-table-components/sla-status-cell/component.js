import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from '@ember/object/computed';

import { getSlaStatus } from 'freshservice/utils/sla-status';

export default class SlaStatusCellComponentComponent extends Component {
	@service() intl;
	@service() moment;
	@service('module-fields') moduleFieldsService;

	@reads('args.row') ticket;

	get value() {
		let onHoldAndActiveStatusIds = this.moduleFieldsService['ticketStatusActiveChoicesIds'];

		if(this.ticket.archived){
			return this.ticket.stats;	
		}

		return getSlaStatus(this.ticket, onHoldAndActiveStatusIds, this.intl, this.moment);
	}

}

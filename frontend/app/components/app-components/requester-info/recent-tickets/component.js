import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';
import { jsonStringify } from "freshservice/utils/common";
import { action } from '@ember/object';
import { task } from 'ember-concurrency';

import snakecaseCamelcase from 'freshservice/utils/snakecase-camelcase'
import { getSlaStatus } from 'freshservice/utils/sla-status';
import { TCPR_PRIORITY_MAPPING } from 'freshservice/constants/property';
export default class RequesterInfo extends Component {
	@tracked recentTicketsList = [];

	@service intl;
	@service moment;
	@service('module-fields') moduleFieldsService;
	@service currentAccount;
	@service exceptionHandler;

	transformRecentTicketsData(recentTickets){
		return recentTickets.map((recentTicket) => {
			return snakecaseCamelcase(recentTicket, false);//Not transforming nested object
		});
	}

	constructor() {
		super(...arguments);
		this.fetchRecentTickets.perform();
		this.requester = this.args.requester;
		this.requesterQueryHash = jsonStringify([{
			"value": [{ "id": this.requester.id, "name": this.requester.name }],
			"condition": "requester_id",
			"operator": "is_in",
			"type": "default"
		}]);
	}

	@task(function* () {
		try{
			const recentTickets = yield this.args.ticketModel.recentTickets();
			this.recentTicketsList = this.transformRecentTicketsData(recentTickets);
		}
		catch(err){
			this.exceptionHandler.handleException(err);
		}
			
	}) fetchRecentTickets;

	@action
	slaStatusValue(ticket) {
		return getSlaStatus(ticket, this.moduleFieldsService['ticketStatusActiveChoicesIds'], this.intl, this.moment);
	}

	get statusName() {
		return this.moduleFieldsService?.ticketFormFieldHash?.status?.label;
	}

	get priorityName() {
		return this.moduleFieldsService?.ticketFormFieldHash?.priority?.label;
	}

	priorityClassName(priorityId) {
		return TCPR_PRIORITY_MAPPING[priorityId]?.class
	}
}

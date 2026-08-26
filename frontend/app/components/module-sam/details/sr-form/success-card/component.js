import Component from '@glimmer/component';
import { action } from '@ember/object';
import { openUrl } from 'freshservice/utils/common';
import {SERVICE_REQUEST_TICKET_PREFIX} from "freshservice/constants/app-constants";

const TICKET_PRIORITY = {
	"1": "low",
	"2": "medium",
	"3": "high",
	"4": "urgent"
};

const TICKET_STATUSES = {
	"2": "open",
	"3": "pending",
	"4": "resolved",
	"5": "closed"
};

export default class SuccessCard extends Component {
	srStatusMapping = TICKET_STATUSES;
	srPriorityMapping = TICKET_PRIORITY;

	@action
	openLegacyUrl(displayId) {
		openUrl('a/tickets', displayId, true);
	}

	@action
	getSrName (item){
		return `${SERVICE_REQUEST_TICKET_PREFIX} ${item.id} ${item.subject}`;
	}
}

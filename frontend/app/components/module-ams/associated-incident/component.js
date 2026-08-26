import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { MODULE_URLS } from 'freshservice/utils/common';
import TimeUtil from 'freshservice/utils/time-util';
import { INCIDENT_ID_PREFIX } from 'freshservice/constants/app-constants';

export default class ModuleAmsAssociatedIncidentComponent extends Component {
	@service moment;
	@service workspaces; //Used in template
	@service currentAccount;
	@service('alerts') alertService;

	get ticket() {
		return {
			url: `/${MODULE_URLS.tickets}/${this.args.ticketDisplayId}`,
			displayId: this.alertService.isMIMImpactsEnabled ? `#${this.args.ticketHumanDisplayId}` :
				`${INCIDENT_ID_PREFIX}${this.args.ticketDisplayId}`,
			dueBy: TimeUtil.getRelativeDateToNow(
				this.args.ticketDueDate,
				this.moment
			),
			relativeDate: TimeUtil.getRelativeDateFromNow(
				this.args.ticketCreatedAt,
				this.moment
			),
			archived: this.args.archived
		};
	}

	get statusLabel() {
		return this.getFieldDetails('status').label;
	}

	get priorityLabel() {
		return this.getFieldDetails('priority').label;
	}

	get statusChoice() {
		return this.getFieldChoice(this.args.statusValue, 'status');
	}

	get priorityChoice() {
		return this.getFieldChoice(this.args.priorityValue, 'priority');
	}

	getFieldDetails(fieldName) {
		return A(this.args.ticketFormFields).findBy('name', fieldName);
	}

	getFieldChoice(fieldId, fieldName) {
		const choices = this.getFieldDetails(fieldName).choices;
		return A(choices).findBy('id', fieldId).value;
	}
}

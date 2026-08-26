import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { reads } from 'macro-decorators';
import TimeUtil from 'freshservice/utils/time-util';
import { TICKET_STATUSES, TICKET_TYPE_MAPPING } from 'freshservice/constants/ticket';
import { SELECT_INCIDENT_TICKET_FIELD_LABELS } from 'freshservice/constants/tickets/common';

export default class AppComponentsSelectIncidentDetails extends Component {
	@reads('args.option') incident;
	@reads('args.metaFields', []) metaFields;
	@reads('args.ticketFields', A([])) ticketFields;

	@service moment;
	@service store;
	@service intl;

	get requesterName() {
		return this.incident.requester?.name || this.incident.requester_name;
	}

	get requesterId() {
		return this.incident.requester?.id;
	}

	@action
	formatValue(fieldName) {
		if (['created_at', 'due_by'].includes(fieldName)) {
			return TimeUtil.getRelativeDateFromNow(this.incident?.[fieldName], this.moment);
		}

		const fieldChoices = this.ticketFields?.find((ticketField) => ticketField.name === fieldName)?.choices || [];
		const selectedFieldChoice = fieldChoices.find((choice) => choice.id === this.incident?.[fieldName]);
		return selectedFieldChoice?.value || this.incident?.[fieldName] || '-';
	}

	fieldLabel(fieldName) {
		if (fieldName in SELECT_INCIDENT_TICKET_FIELD_LABELS) {
			return this.intl.t(SELECT_INCIDENT_TICKET_FIELD_LABELS[fieldName]);
		}
		const ticketFields = this.ticketFields.find((ticketField) => ticketField.name === fieldName);
		return ticketFields?.label || fieldName;
	}

	get formattedMetaFields() {
		return this.metaFields.map((field) => ({
			label: this.fieldLabel(field),
			value: typeof field?.renderValue === 'function' ? field.renderValue(this.incident) : this.formatValue(field)
		}));
	}

	get incidentStatus() {
		return TICKET_STATUSES[this.incident.status];
	}

	get humanDisplayId() {
		const ticketPrefix = TICKET_TYPE_MAPPING[this.incident?.ticket_type]?.prefix || 'INC';
		const humanDisplayId = this.incident.human_display_id || `${ticketPrefix}-${this.incident.display_id}`;
		return `#${humanDisplayId}`;
	}
}

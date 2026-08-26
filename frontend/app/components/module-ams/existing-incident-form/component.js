import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { INCIDENT_TYPES, ASSOCIATE_INCIDENT_META_FIELDS } from 'freshservice/constants/ams/common';
import { getDataFromAlert } from 'freshservice/utils/modules/ams/alert';
import { ALERT_SOURCE_ID } from 'freshservice/constants/ticket';

export default class ExistingIncidentForm extends Component {
	@service moment;
	@service intl;
	@service currentAccount;

	@tracked selectedIncident = null;

	metaFields = ASSOCIATE_INCIDENT_META_FIELDS;

	get isDetachAlertFlagEnabled() {
		return this.currentAccount.hasTempFeature('itom_dis_alert_inc');
	}

	get incidentType() {
		return getDataFromAlert(this.args.model , 'incidentType');
	}

	get incidentSearchQuery() {
		return `"ticket_type_id:${INCIDENT_TYPES[this.incidentType.toUpperCase()].value}${!this.isDetachAlertFlagEnabled ? ` and source:${ALERT_SOURCE_ID}` : ''}"`;
	}

	get incidentQueryHash() {
		return [
			{
				condition: 'ticket_type',
				operator: 'is_in',
				value: [INCIDENT_TYPES[this.incidentType.toUpperCase()].capitalizedText],
				type: 'default'
			},
			!this.isDetachAlertFlagEnabled && {
				condition: 'source',
				operator: 'is_in',
				value: [ALERT_SOURCE_ID.toString()],
				type: 'default'
			}
		].filter(Boolean);
	}

	get searchIncidentPlaceholder() {
		return `fs.common.placeholders.search_existing_${this.incidentType}`
	}

	get searchSuggestionTitle() {
		return `fs.ams.details.incident_association.recent_${this.incidentType.toLowerCase()}s`;
	}

	get emptyMessage() {
		return `fs.ams.details.incident_association.no_matching_${this.incidentType.toLowerCase()}_found`;
	}

	@action
	onSubmit() {
		this.args.onSubmit({
			operation: `existing_${this.incidentType}`,
			values: {
				displayId: [this.selectedIncident.display_id],
				refId: this.selectedIncident?.stats?.ticket_id || this.selectedIncident.id
			}
		});
	}
}

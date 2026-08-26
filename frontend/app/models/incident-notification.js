import Model, { attr } from '@ember-data/model';
import { fragmentArray } from 'ember-data-model-fragments/attributes';

export default class IncidentNotifications extends Model {

	@attr('number') incidentId;
	@attr('number') status;
	@attr('number') incidentDisplayId;
	@attr('string') updatedBy;
	@attr("date") updatedAt;

	@fragmentArray('fragments/oncall-schedule/group-notification') groupNotifications;
	@fragmentArray('fragments/oncall-schedule/agent-notification') agentNotifications;
	
}
import { Factory } from 'miragejs';
import faker from 'faker';

import AgentsGroups from 'freshservice/mirage/fixtures/agents_groups';

export default Factory.extend({
	title() {
		return faker.lorem.words(4);
	},
	state: 0,
	primary: 0,
	workspace_id: 1,
	is_related_incident_enabled: true,
	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},
	afterCreate(postIncidentReportTemplate, server) {
		if (!postIncidentReportTemplate.createdBy) {
			const userData = AgentsGroups.agents[0];
			let agent = server.create('agent', userData)
			postIncidentReportTemplate.update({
				created_by: agent.id,
				createdBy: agent
			});
		}
	},
});

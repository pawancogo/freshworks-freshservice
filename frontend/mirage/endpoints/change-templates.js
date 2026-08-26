import templatesList from 'freshservice/mirage/fixtures/change-templates';
import changes from 'freshservice/mirage/fixtures/changes';
import { deepCloneNestedObject } from 'freshservice/utils/common';

export default function ticketTemplates(server) {
	server.get('/api/_/change-templates', () => ({
		change_templates: templatesList
	}));

	server.get('/api/_/change-templates/:id', (schema, request) => {
		if(request.params.id === 'search') {
			const { q } = request.queryParams;
			const changeTemplates = schema.db.changeTemplates.filter(template => template.name.includes(q));
			return { change_template: changeTemplates };
		}

		const changeTemplateIdWithPlanningFields = '3';
		const changeSubject = request.params.id === changeTemplateIdWithPlanningFields ? 'Change Template With PlanningFields' : 'Upgrade Web Server';

		let changeTemplates = Object.assign(templatesList.find((item) => item.id === request.params.id),
			{ template_data: changes.find((t) => t.subject === changeSubject) }
		);

		let changeTemplatesClone = deepCloneNestedObject(changeTemplates)
		delete changeTemplatesClone.template_data.id;
		delete changeTemplatesClone.template_data.requester;

		return { change_template: changeTemplatesClone };
	});
}

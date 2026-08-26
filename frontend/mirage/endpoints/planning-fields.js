import problemPlanningFields from 'freshservice/mirage/fixtures/problem-planning-fields';
import changePlanningFields from 'freshservice/mirage/fixtures/change-planning-fields';

import { singularize } from 'ember-inflector';

const fields = {
	problem: problemPlanningFields,
	change: changePlanningFields
}

export default function planningFieldsRoutes(server) {

	//server.get('/api/_/changes/:id/planning-fields', () => {
	// 		NOTE : Module specific separate endpoints are present inside `/endpoints/changes.js`
	// 		& `/endpoints/problems.js` and not in here!!
	//};

	server.delete('/api/_/:module/:module_id/planning-fields/:planning_field_type', () => {
		return new Response(204, {}, {});
	});

	// Ex: `/api/_/changes/557/planning-fields?id=change_impact`
	server.post('/api/_/:module/:module_id/planning-fields', (schema, request) => {
		const body = JSON.parse(request.requestBody);
		let { module, module_id } = request.params;
		const { id } = request.queryParams;

		module = singularize(module);

		if (body?.description) {
			return {
				[`${module}_planning_field`]: {
					id: 4,
					description: '<div>Test content for POST</div>',
					description_text: 'Test content for POST',
					name: id,										// ex: name: 'change_impact'
					[`${module}_id`]: module_id // ex: change_id: 557
				}
			};
		} else {
			return new Response(400, {}, {})
		}
	});

	server.put('/api/_/:module/:module_id/planning-fields/:planning_field_type', (schema, request) => {
		let { module, planning_field_type } = request.params;
		module = singularize(module);
		let _fields = fields[module];
		let _field = _fields.find(({ name }) => name === planning_field_type);

		return {
			[`${module}_planning_field`]: _field
		};
	});
}

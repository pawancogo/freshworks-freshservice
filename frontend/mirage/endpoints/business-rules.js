import { A } from '@ember/array';
import BUSINESS_RULES, { workspaceBusinessRules }  from 'freshservice/mirage/fixtures/business-rules';
import SR_BUSINESS_RULES from 'freshservice/mirage/fixtures/service-request-br';
import DEPARTMENTS from 'freshservice/mirage/fixtures/departments';
import LOCATIONS from 'freshservice/mirage/fixtures/locations';

export default function businessRules(server) {
	const user = {
		"department_ids": [],
		"group_ids": [],
		"reporting_manager_id": null,
		"role_ids": [1],
		"first_name": "Support",
		"last_name": null,
		"job_title": null,
		"email": "sample@freshservice.com",
		"phone": null,
		"mobile": null,
		"department_head": false,
		"time_zone": "Chennai",
		"time_format": "12h",
		"language": "en",
		"vip_user": false,
		"location_id": null
	};

	function getServiceRequestBusinessRules(itemId) {
		let itemIdWithChildItemId = [itemId];

		if(itemId === '73') { //Bundle item 
			itemIdWithChildItemId = itemIdWithChildItemId.concat(['30','74','4','32']); //Including child item IDs in the api
		}
		return {
			business_rules: A(SR_BUSINESS_RULES).filter(rule => itemIdWithChildItemId.includes(String(rule.item_id))),
			user
		};
	}

	// 1.
	server.get('/api/_/business_rules', (_schema, request) => {
		const { module_type: moduleType } = request.queryParams;

		if (moduleType === 'service_request') {
			return getServiceRequestBusinessRules(request.queryParams.item_id);
		}

		// TODO: Use db.business_rules.where() instead of A(BUSINESS_RULES).filter() once we have a proper db setup

		return { business_rules: A(BUSINESS_RULES), user };
	});

	// 2.
	server.get('/lookup_choices', (_schema, request) => {
		let searchResults;
		if(request.queryParams.field_name.toLowerCase().includes('location')) {
			searchResults = A(LOCATIONS).filter(location => location.name.toLowerCase().includes(request.queryParams.q.toLowerCase()));
		} else {
			searchResults = A(DEPARTMENTS)[0].departments.filter(dept => dept.name.includes(request.queryParams.q));
		}
		return { results: searchResults.map(option => ({id: option.id, value: option.name, workspace: option.workspace})) };
	});

	// 3. WS specific BRs
	server.get('/api/_/ws/:id/business_rules', (schema, request) => {
		let wsId = parseInt(request.params.id);
		const { module_type, form_type } = request.queryParams;

		if (module_type === 'change') {  // New & details pages
			return {
				business_rules: schema.db.businessRules?.where({ workspace_id: wsId, form_type }),
				user: {...user, 'workspace_ids': [1]}
			}
		} else if (module_type === 'service_request') {
			return getServiceRequestBusinessRules(request.queryParams.item_id);
		}

		return {
			// Until all BR fixture usages are moved into factories, we will return from fixtures
			business_rules: A(workspaceBusinessRules).filterBy('workspace_id', wsId) || [],
			user: user || {}
		};
	});

	// 4. WS specific BRs (itil-business-rule)
	server.get('/api/_/itil-business-rule/ws/:id/:module/configs/executor-configs', (schema, request) => {
		let wsId = parseInt(request.params.id);
		const { form_type } = request.queryParams;

		return {
			business_rules: schema.db.businessRules?.where({ workspace_id: wsId, form_type }),
			user: { ...user, 'workspace_ids': [1] }
		};
	});
}

import applicationSrPartialSuccess from "freshservice/mirage/fixtures/application-sr-partial-success";
import applicationSrSuccess from "freshservice/mirage/fixtures/application-sr-success";
import syncStatuses from 'freshservice/mirage/fixtures/sync-status';

const SAMSTATUSCODEMAP = {
	0: 'all_software',
	1: 'blacklisted',
	2: 'ignored',
	3: 'managed'
};

const APIFIXTUREMAP = {
	'installations': 'applicationInstallations',
	'users': 'applicationUsers',
	'licenses': 'applicationLicenses',
	'saasAction': 'saasActionFields'
};

const APIROOTVARMAP = {
	'installations': 'installations',
	'users': 'application_users',
	'licenses': 'licenses'
};

import {
	A
} from '@ember/array';

export default function(server) {
	/* save calls start */

	// save application
	server.post('/api/_/applications', (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);
		requestBody.id = 1;

		schema.sams.create(requestBody);

		return {
			application: {
				id: requestBody.id,
				name: requestBody.name,
				description: requestBody.description,
				notes: requestBody.notes,
				application_type: requestBody.application_type,
				status: requestBody.status
			}
		};

	});

	// add installation
	server.post('/api/_/applications/:id/installations', (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);

		requestBody.asset = {
			name: 'Apple macbook'
		};

		schema.applicationInstallations.create(requestBody);

		return {
			message: 'success'
		};
	});

	// user add
	server.post('/api/_/applications/:id/users', (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);
		let user = requestBody.application_users[0];

		schema.applicationUsers.create(user);

		return {
			message: 'success'
		};
	});

	// create service item for saas actions
	server.post('/api/_/saas_actions/create_service_item', () => {
		return {
			message: 'success'
		};
	});

	// create service request for saas action
	server.post('/api/_/saas_actions/trigger_action', () => {
		return {
			message: 'success'
		};
	});

	server.post('/api/_/applications/move-discovered-apps-to-in-review', () => {
		return {
			message: 'success'
		};
	});

	//fetching  saas action statuses
	server.get('/api/_/saas_actions/status', (schema, request) => {
		let aktion = request.queryParams.aktion;
		if(aktion == 1){
			return {"status":"in_progress"};
		}else if(aktion == 2){
			return applicationSrSuccess;
		}else if(aktion == 3){
			return applicationSrPartialSuccess;
		}else if(aktion == 4){
			return {"success":[],"failure":[1],"status":"failure"};
		}
	});

	//saas action fields
	server.get('/api/_/saas_action_fields', () => {
		return APIFIXTUREMAP.saasAction;
	});

	/* save calls end */

	/* list calls start */

	// application list
	server.get('/api/_/applications', (schema, request) => {

		// fetch status from filter params
		let status = request.queryParams.filter && request.queryParams.filter[0]
			? request.queryParams.filter[0].value
			: null;

		let searchTerm = request.queryParams.search_term;
		let apps = A(schema.db.sams);
		let filteredApps = [];

		if (status) {
			filteredApps = searchTerm
				? A(apps.filterBy('status', status)).filterBy('name', searchTerm)
				: apps.filterBy('status', status);
		} else {
			filteredApps = searchTerm
				? apps.filterBy('name', searchTerm)
				: apps;
		}

		return {
			applications: filteredApps,
			meta: {
				count: filteredApps.length
			}
		};
	});

	//Get for Application fields
	server.get('/api/_/application_fields', (schema) => {
		let appFields = A(schema.db.applicationFields);

		return {
			applicationFields: appFields
		};
	});

	//Get for Application fields
	server.get('/api/_/saas_action_fields', (schema) => {
		let appFields = A(schema.db.saasActionFields);
		return {
			saasActionFields: appFields
		};
	});

	// insights summary api
	server.get('/api/_/application_insights/summary', () => {
		return {
			needs_review: 2,
			unmanaged: 1
		}
	});

	// operational insights api
	server.get('/api/_/application_insights', (schema,request) => {
		let tabType = request.queryParams.type;
		let data;

		switch (tabType) {
			case 'operational':
				data = {
					insights: [
						{
							application_id: 1,
							application_name: "Google G Suite",
							application_category: "Office Suites Software",
							insight_type: "no_license"
						}
					],
					meta: {
						operational_count: 1,
						compliances_count: 1,
						usage_count: 1
					}
				}
				break;
			case 'compliances':
				data = {
					insights: [
						{
							application_id: 1,
							application_name: "Google G Suite",
							application_category: "Office Suites Software",
							insight_type: "user_deactivated"
						}
					],
					meta: {
						compliances_count : 1
					}
				}
				break;
			case 'usage':
				data = {
					insights: [
						{
							application_id: 2,
							application_name: "New Relic",
							application_category: "Cloud Monitoring",
							insight_type: "no_usage",
							user_count: 1,
							potential_savings: 300,
							billing_cycle: 6,
							currency_symbol: "$"
						}
					],
					meta: {
						usage_count : 0
					}
				}
		}
		return data;
	});

	// installation, user and license list common end point
	server.get('/api/_/applications/:id/:module', (schema, request) => {
		let moduleName = request.params.module;
		let fixtureName = APIFIXTUREMAP[moduleName];
		let returnRoot = APIROOTVARMAP[moduleName];
		let itemList = A(schema.db[fixtureName]);
		let orberBy = request.queryParams.order_by;
		let directionMultiplier = request.queryParams.order_type === 'asc' ? 1 : -1;

		let ret = {
			meta: {
				count: itemList.length
			}
		};
		itemList = itemList.sort((a, b) => {
			let order = (a[orberBy] > b[orberBy]) ? 1 : -1;
			return directionMultiplier * order;
		});

		ret[returnRoot] = itemList;

		return ret;
	});

	/* list calls end */

	/* show calls start */

	// get application
	server.get('/api/_/applications/:id', (schema, request) => {
		let {
			id
		} = request.params;

		let app = A(schema.db.sams).findBy('id', id);
		// required as while creating a sam managedBy wont be send but intern will be generated from BE
		app.managed_by = {
			name: 'support agent',
			avatar_url: 'image-url'
		};
		app.manufacturer = {
			name: 'Freshworks'
		};

		return {
			application: app
		};
	});

	// license association
	server.get('/api/_/contracts/:id', (schema, request) => {
		let {
			id
		} = request.params;

		let contract = A(schema.db.applicationLicenses).findBy('id', id);

		return {
			contract
		};
	});

	// user belongs to reference
	server.get('/api/_/users/:id', (schema, request) => {
		let {
			id
		} = request.params;

		let user = A(schema.db.users).findBy('id', id);

		return {
			user
		};
	});

	// Application summary
	server.get('/api/_/applications/:id/summary', () => {
		return {
			usage_overview: {},
			utilization_overview: {},
			license_overview: {}
		};
	});

	/* show calls end */

	/* delete calls start */

	// delete application
	server.delete('/api/_/applications/:id', (schema, request) => {
		let {
			id
		} = request.params;

		schema.db.sams.remove(id);
	});

	// installation, user and license delete common end point
	server.delete('/api/_/applications/:id/:module', (schema, request) => {
		let id = request.queryParams.device_ids;
		let moduleName = request.params.module;
		let fixtureName = APIFIXTUREMAP[moduleName];

		schema.db[fixtureName].remove(id);
	});

	/* delete calls end */

	/* edit/bulk update calls start */

	// application bulk update
	server.put('/api/_/applications/bulk', (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);
		let apps = A(schema.sams.all().models);
		let updateParams = {};

		requestBody.ids.forEach((id) => {

			updateParams = requestBody.status_id
				? {
					status_id: requestBody.status_id,
					status: SAMSTATUSCODEMAP[requestBody.status_id]
				}
				: {
					category: requestBody.category
				};

			apps.findBy('id', id.toString()).update(updateParams);
		});

		return {
			applications: {
				succeeded: requestBody.ids.length,
				failed: requestBody.ids.length
			}
		};

	});

	// insights dismiss api
	server.put('/api/_/application_insights/:id', (_, request) => {
		let {
			id
		} = request.params;

		return {
			application_insight: {
				"application_id": id,
				"reviewed": true
			}
		}
	});

	// user add
	server.put('/api/_/applications/:id/users', (schema, request) => {
		let licenseId = JSON.parse(request.requestBody).application_users[0].license_id;
		let users = A(schema.applicationUsers.all().models);

		users.findBy('id', '1').update({ license_id: licenseId });

		return {
			message: 'success'
		};
	});

	/* edit/bulk update calls end */

	/* search calls start */

	// Product directory case - vendor search
	server.get('/api/_/vendors/search', () => {
		return {
			'vendors': [{
				'id': 372846,
				'name': 'Freshworks'
			}]
		};
	});

	// asset search
	server.get('/api/_/search/assets', () => {
		return {
			'results': [{
				'id': 1,
				'name': 'Apple macbook',
				'display_id': 58
			}]
		};
	});

	// user search
	server.get('/api/_/search/autocomplete/requesters', () => {
		return {
			'results': [{
				'id': 1,
				'value': 'Aaron',
				'details': "Aaron <aaron@yopmail.com>"
			}, {
				'id': 2,
				'value': 'FS',
				'details': 'FS <fs@freshworks.com>'
			}]
		};
	});

	// category search end point
	server.get('/api/_/application_categories/suggest', (schema, request) => {

		let searchTerm = request.queryParams.search_term || request.queryParams.q;
		let categories = A(schema.db.applicationCategories);

		return {
			application_categories: categories.filterBy('name', searchTerm)
		};
	});

	// Product directory case - fetch software from directory
	server.get('/api/_/softwares', () => {
		return {
			'software': [{
				'id': 141,
				'name': 'Freshservice',
				'publisher_name': 'Freshworks',
				'description': null,
				'category': ['IT Service Management'],
				'logo_url': 'https://assets10.freshgenie.com/data/directory/software/staging/original/Freshservice'
			}]
		};
	});

	server.get('/api/_/softwares/:id', (_, request) => {
		return {
			'software': [{
				id: request.params.id,
				'name': 'Freshservice',
				'publisher_name': 'Freshworks',
				'description': null,
				'category': ['IT Service Management'],
				'logo_url': 'https://assets10.freshgenie.com/data/directory/software/staging/original/Freshservice'
			}]
		}
	});

	/* search calls end */

	server.get('/api/_/applications/:id/relationships', (schema) => {
		return {
			relationships: schema.db.relationshipMaps[0],
			meta: schema.db.relationshipMaps[0].meta
		};
	});

	server.get('/api/_/saas-discovery/overview', () => {
		return {
			"overview": [
			  {
				"config_id": "testm365ind59055551",
				"overall_status": "IN_PROGRESS",
				"integration_id": "microsoft 365",
				"integration_display_name": "Microsoft 365 - SaaS Management",
				"image_url": "/images/saas_management/office365_logo.svg"
			  },
			  {
				"config_id": "gsuite_rearch_config_222",
				"overall_status": "IN_PROGRESS",
				"integration_id": "gsuite",
				"integration_display_name": "Gsuite - Orch",
				"image_url": "/images/saas_management/gsuite_logo.svg"
			  },
			  {
				"config_id": "gsuite_rearch_config_221",
				"overall_status": "IN_PROGRESS",
				"integration_id": "gsuite",
				"integration_display_name": "Gsuite - Orch",
				"image_url": "/images/saas_management/gsuite_logo.svg"
			  },
			  {
				"config_id": "testm365ind590554453",
				"overall_status": "INCOMPLETE",
				"integration_id": "microsoft 365",
				"integration_display_name": "Microsoft 365 - SaaS Management",
				"image_url": "/images/saas_management/office365_logo.svg"
			  },
			  {
				"config_id": "gsuite_rearch_config_206",
				"overall_status": "INCOMPLETE",
				"integration_id": "gsuite",
				"integration_display_name": "Gsuite - Orch",
				"image_url": "/images/saas_management/gsuite_logo.svg"
			  },
			  {
				"config_id": "gsuite_rearch_config_191",
				"overall_status": "INCOMPLETE",
				"integration_id": "gsuite",
				"integration_display_name": "Gsuite - Orch",
				"image_url": "/images/saas_management/gsuite_logo.svg"
			  },
			  {
				"config_id": "227ff4566e3f4a7ea7d1e16d4030fe3c",
				"overall_status": "FAILED",
				"integration_id": "gsuite",
				"integration_display_name": "Gsuite - Orch",
				"image_url": "/images/saas_management/gsuite_logo.svg"
			  },
			  {
				"config_id": "gsuite_rearch_config_217",
				"overall_status": "FAILED",
				"integration_id": "gsuite",
				"integration_display_name": "Gsuite - Orch",
				"image_url": "/images/saas_management/gsuite_logo.svg"
			  },
			  {
				"config_id": "gsuite_rearch_config_216",
				"overall_status": "FAILED",
				"integration_id": "gsuite",
				"integration_display_name": "Gsuite - Orch",
				"image_url": "/images/saas_management/gsuite_logo.svg"
			  }
			],
			"meta": {
			  "exit-code": 0,
			  "message": "success",
			  "route_id": "get.saas.sync.status.overview",
			  "user_message": "User message not set for key: user_messages.get.saas.sync.status.overview.0",
			  "status_count": {
				"incomplete": 13,
				"failed": 19,
				"in_progress": 94
			  }
			}
		  }
	});

	server.get('/api/_/applications/saas-app-stats', () => {
		return {
			"total_apps": 1,
			"total_users": 1
		};
	});

	server.get('/api/_/application-sync-statuses/:id', (_, request) => {
		const { id } = request.params;
		const syncStatusObj = syncStatuses.find((syncStatus) => syncStatus.application_id == +id);
		if(syncStatusObj) {
			return {
				'application_sync_status': { ...syncStatusObj },
			}
		}
		return {
			'application_sync_status': {
				'application_id': id,
				'app_user_sync_status': 'IN_PROGRESS',
				'app_user_usage_sync_status': 'IN_PROGRESS',
				'total_user_count': 300,
				'success_user_count': 200,
				'overall_status': 'IN_PROGRESS',
				'has_sync_status': true,
				'config_id': id,
				'integration_id': 'slack',
			},
		};
	});

	server.get('/api/_/application-sync-statuses', () => {
		return {
			"application_sync_statuses": syncStatuses,
			"meta": {
				"exit-code": 0,
				"message": "Sync Status Overview fetched Successfully",
				"route_id": "get.saas.syncstatuses.app",
			}
		}
	});

	server.put('/api/_/applications/:id', () => {

		return {
			errors: [{
				detail: {
					code: 'application_ignore_status_change_restricted',
					message: 'The status change for this ignored software is restricted due to detected duplicates.'
				}
			}]
		};

	}, 500);
}

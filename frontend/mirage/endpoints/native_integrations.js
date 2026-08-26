import { A } from '@ember/array';
import moment from 'moment';

import logMeInAppWidget from 'freshservice/mirage/fixtures/logmein';
import { FREHBOOKS } from 'freshservice/mirage/constants/integrations/time-entry-apps';
import {
	PROJECTS,
	PROJECTS_AIS, AIS_CREATE_META, AIS_925,
	PROJECTS_FS, FS_CREATE_META, FS_166,
	REPORTER_AUTO_COMPLETE_RESPONSE, AIS_CREATE_META_NEW, FS_CREATE_META_NEW
} from 'freshservice/mirage/constants/integrations/jira';

import pagerDutyConfig from '../helpers/pagerduty';
import { getSalesforceConfig, httpProxySalesforce } from './salesforce';
import { staff, client, project, task } from 'freshservice/mirage/constants/integrations/freshbooks';

const DEF_TIME_FORMAT = 'h:mm A';
const DEFAULT_START_TIME = '12:00 AM';
const DEFAULT_END_TIME = '12:30 AM';

export default function nativeIntegrationsRoutes(server) {
	server.loadFixtures('nativeIntegrations');
	server.loadFixtures('harvests');
	server.loadFixtures('quickbooks');
	server.loadFixtures('pivotalTrackers');


	server.get("/integrations/refresh_access_token/quickbooks", () => {
		return { access_token: "CA7eaHjIHz5NxeIJoFK9krqaeZrPLwmMmgI_XiQiIkQ" }; //sample access token
	});

	server.get('api/_/application/ticket_details/list_apps', (schema) => {
		return A(schema.db.nativeIntegrations)[0].listApps;
	});

	server.get('api/_/application/problem_details/list_apps', () => {
		return { widget_data: { native_apps_list: ["jira"] } }; // Only JIRA is supported in Problem details
	});

	server.get('api/_/application/change_details/list_apps', () => {
		return { widget_data: { native_apps_list: ['jira'] } }; // Only JIRA is supported in Change details
	});


	server.get('/api/_/api_integrations/freshbooks_api/fetch_staff', () => {
		return staff;
	});

	server.get('api/_/application/release_details/list_apps', () => {
		return { widget_data: { native_apps_list: ['jira'] } }; // Only JIRA is supported in Change details
	});

	server.get('/api/_/application/:app_name/widget', (schema, request) => {
		let app_name = request.params.app_name;
		let queryParams = request.queryParams;
		let { item_id } = queryParams;
		if (app_name == 'pivotal_tracker') {
			let pivotalTrackerRecord = A(schema.db.pivotalTrackers)[0];
			if (request.queryParams.item_id == 375) {
				return pivotalTrackerRecord.PtWidgetData;
			}
			else {
				return pivotalTrackerRecord.PtWidgetDataNoIntegration;
			}
		}
		else if (app_name == 'jira') {
			let jiraData = A(schema.db.nativeIntegrations);
			let res = jiraData[0].appWidgetNotLinked;
			res.widget_data.item_info.display_id = item_id;
			if (request.queryParams.item_id == 4057) {
				res.widget_data.app_info.configs.on_prem = true;
			} else {
				res.widget_data.app_info.configs.on_prem = false;
			}
			return res;
		}
		else if (app_name === 'salesforce') {
			return getSalesforceConfig(request)
		} else if (app_name === 'pagerduty') {
			return pagerDutyConfig(request);
		} else if (app_name === 'logmein') {
			if (request.queryParams.item_id === '375') {
				return logMeInAppWidget.success_config;
			}
			else {
				return logMeInAppWidget.error_config;
			}
		} else if (app_name === 'office365') {
			let office365Data = A(schema.db.nativeIntegrations);
			return office365Data[0].office365AppWidgetData;
		}
		else if (app_name === 'freshbooks') {
			if (request.queryParams.item_id === '1') {
				return FREHBOOKS['1'];
			}
		} else if (app_name === 'quickbooks') {
			let quickbooksData = A(schema.db.nativeIntegrations);
			let res = quickbooksData[0].quickbooksAppWidget;
			res.widget_data.item_info.display_id = item_id;
			if (request.queryParams.item_id == 375) {
				res.widget_data.item_info.requester = {"id": 3754, "name": "Emiley", "email": "Birds@Intuit.com"};
			} else if (request.queryParams.item_id == 373) {
				res.widget_data.item_info.requester = {"id": 3744, "name": "Cool Cars", "email": "ritikesh@intuit.com"}
			}
			return res;
		} else if (app_name === 'harvest') {
			let harvestData = A(schema.db.nativeIntegrations);
			let res = harvestData[0].harvestAppWidget;
			res.widget_data.item_info.display_id = item_id;
			return res;
		}
	});

	server.get('/api/_/api_integrations/freshbooks_api/fetch_clients', () => {
		return client;
	});

	server.get('/api/_/api_integrations/freshbooks_api/fetch_projects', () => {
		return project;
	});

	server.get('/api/_/api_integrations/freshbooks_api/fetch_tasks', () => {
		return task;
	});


	server.get('/api/_/integrations/jira/projects', () => {
		return PROJECTS;
	});

	server.post('/api/_/integrations/jira/link', (_, request) => {
		// Ex: request.requestBody - {
		//  "remote_key": "AIS-925",
		//  "local_integratable_id": 1019732768,
		//  "local_integratable_type": "issue-tracking-ticket",
		//  "localIssue_data": "#INC-43253 (https://ritikesh.freshservice.com/a/tickets/43253) - Webserver's disc problem"
		//}
		const { remote_key, local_integratable_id, local_integratable_type } = request.requestBody;
		const TYPE = {
			"issue-tracking-ticket": "Helpdesk::Ticket",
			"issue-tracking-problem": "Itil::Problem"
		};

		return {
			"integrated_resource": {
				"id": 1000129935,
				"installed_application_id": 99,
				"remote_integratable_id": remote_key,
				"local_integratable_id": local_integratable_id,
				"local_integratable_type": TYPE[local_integratable_type],
				"account_id": 24241,
				"created_at": "2023-04-28T12:58:29+05:30",
				"updated_at": "2023-04-28T12:58:29+05:30",
				"config_data": {},
				"custom_field": "customfield_10052"
			}
		}
	});

	server.post('/api/_/integrations/jira/issues', (_, request) => {
		/**
		 * request.requestBody - {
		 * 	"fields":{},
		 * 	"local_integratable_id":1019762368,
		 * 	"local_integratable_type":"issue-tracking-ticket",
		 * 	"localIssue_data":"#INC-43253 (https://ritikesh.freshservice.com/a/tickets/43253) - Webserver's disc problem"
		 * }
		 */
		const { local_integratable_id, local_integratable_type } = request.requestBody;
		const TYPE = {
			"issue-tracking-ticket": "Helpdesk::Ticket",
			"issue-tracking-problem": "Itil::Problem"
		};

		return {
			"integrated_resource": {
				"id": 1000129935,
				"installed_application_id": 99,
				"remote_integratable_id": "FS-166",
				"local_integratable_id": local_integratable_id,
				"local_integratable_type": TYPE[local_integratable_type],
				"account_id": 24241,
				"created_at": "2023-04-28T12:58:29+05:30",
				"updated_at": "2023-04-28T12:58:29+05:30",
				"config_data": {},
				"custom_field": "customfield_10052"
			}
		}
	});

	server.post('/api/_/integrations/jira/unlink', () => {
		// Ex: request.requestBody - { "id":1000129914, "remote_key":"AIS-925" }
		return { status: true };
	});

	server.delete('/api/_/integrations/jira/:integration_id', () => {
		// Ex: request.requestBody - {"id":1000129929, "remote_integratable_id":"AIS-925", "deleteSubtasks":true}
		return { status: true };
	});

	function handleNativeIntegrationRequests(status, data){
		return {
			status: status,
			content_type: "application/json",
			text: JSON.stringify(data),
		}
	}

	server.post('/api/_/http_request_proxy/fetch', (schema, request) => {
		let req = JSON.parse(request.requestBody);
		const restUrl = req.rest_url;
		const requiredKeys = req.required_keys;
		if (req?.domain?.includes("salesforce")) {
			return httpProxySalesforce(request);
		} else if (req?.domain?.includes("quickbooks")) {
			let quickbooksRecord = A(schema.db.quickbooks)[0];
			if (quickbooksRecord) {
				switch (true) {
					case restUrl.includes("count(*) from employee"):
						return handleNativeIntegrationRequests(200, quickbooksRecord.empCount)
					case restUrl.includes("select count(*) from customer"):
						return handleNativeIntegrationRequests(200, quickbooksRecord.customerCount)
					case restUrl.includes("select count(*) from Item where type ='service'"):
						return handleNativeIntegrationRequests(200, quickbooksRecord.serviceCount)
					case restUrl.includes("PrimaryEmailAddr from employee"):
						return handleNativeIntegrationRequests(200, quickbooksRecord.Employees)
					case restUrl.includes("select * from customer startposition 1 maxresults 1000"):
						return handleNativeIntegrationRequests(200, quickbooksRecord.Customer)
					case restUrl.includes("select * from Item where type ='service' startposition 1 maxresults 1000"):
						return handleNativeIntegrationRequests(200, quickbooksRecord.Services)
					case restUrl.includes("/timeactivity/"):
						return handleNativeIntegrationRequests(200, quickbooksRecord.deletedData1)
					case restUrl.includes("/timeactivity?operation=delete"):
						return handleNativeIntegrationRequests(200, quickbooksRecord.deletedData2)
					case restUrl.includes("/timeactivity"):
						return handleNativeIntegrationRequests(200, quickbooksRecord.timeActivity)
					default:
						return "Something went wrong";
				}
			}
		} else if (req.app_name === 'harvest') {
			let harvestRecord = A(schema.db.harvests)[0];
			if (harvestRecord) {
				switch (true) {
					case (restUrl === 'daily'):
						return handleNativeIntegrationRequests(200, harvestRecord.harvestData)
					case (restUrl === 'daily/add'):
						return handleNativeIntegrationRequests(200, harvestRecord.fetchedHarvestData)
					case (restUrl === '/tasks'):
						return handleNativeIntegrationRequests(200, harvestRecord.harvestTaskData)
					case restUrl.includes("/task_assignments/add_with_create_new_task"):
						return {
							"text": "{}",
							"content_type": "application/json",
							"status": 201,
							"x-headers": {}
						};
					case restUrl.includes("daily/update"):
						return handleNativeIntegrationRequests(200, harvestRecord.fetchedHarvestData)
					case restUrl.includes("daily/delete"):
						return {
							"text": "",
							"content_type": "application/json",
							"status": 200,
							"x-headers": {}
						};
					default:
						return "Something went wrong";

				}
			}
		}
		if (req.app_name === 'jira' && requiredKeys != null) {
			if (req.request_type === 'fetch_projects' && requiredKeys.project_key === 'AIS') {
				return PROJECTS_AIS;
			}
			else if (req.request_type === 'fetch_projects' && requiredKeys.project_key === 'FS') {
				return PROJECTS_FS;
			}
			else if (req.request_type === 'fetch_issue' && requiredKeys.issue_id === 'AIS-925') {
				return AIS_925;
			}
			else if (req.request_type === 'fetch_issue' && requiredKeys.issue_id === 'FS-166') {
				return FS_166;
			}
			else if (req.request_type === 'fetch_onprem_fields_of_issue' && requiredKeys.project_id === '10003' && requiredKeys.issue_type_id === '10002') {
				return AIS_CREATE_META;
			}
			else if (req.request_type === 'fetch_cloud_fields_of_issue' && requiredKeys.project_id === '10003' && requiredKeys.issue_type_id === '10002') {
				return AIS_CREATE_META_NEW;
			}
			else if (req.request_type === 'fetch_cloud_fields_of_issue' && requiredKeys.project_id === '10002' && requiredKeys.issue_type_id === '10002') {
				return FS_CREATE_META_NEW;
			}
			else if (req.request_type === 'fetch_onprem_fields_of_issue' && requiredKeys.project_id === '10002' && requiredKeys.issue_type_id === '10002') {
				return FS_CREATE_META;
			}
			else if (req.request_type === 'get_assignable_users' && requiredKeys.project_key === 'FS' && requiredKeys.query_string === 'query' && requiredKeys.search_text === 'admin') {
				return REPORTER_AUTO_COMPLETE_RESPONSE;
			}
		}
		if (req.app_name === 'pivotal_tracker') {
			let pivotalTrackerRecord = A(schema.db.pivotalTrackers)[0];
			if (pivotalTrackerRecord) {
				switch (true) {
					case (restUrl === 'services/v5/projects'):
						return handleNativeIntegrationRequests(200, pivotalTrackerRecord.GetAllProjects);
					case (restUrl === 'services/v5/projects/2091855/stories'):
						return handleNativeIntegrationRequests(200, pivotalTrackerRecord.CreateStoryResponse);
					case (restUrl === 'services/v5/projects/2091855/stories/181369174'):
						return handleNativeIntegrationRequests(200, pivotalTrackerRecord.GetStory);
					case (restUrl === 'services/v5/projects/2091855/webhooks'):
						return handleNativeIntegrationRequests(200, pivotalTrackerRecord.webhooks);
					default:
						return "Something went wrong";
				}

			}
		}
		else if (restUrl == 'SSO/GetLoginTicket.aspx?ssoid=abc@freshworks.com&Password={{password}}&CompanyID=123456') {
			return { "text": "\"OK:https://secure.logmeinrescue.com/SSO/Login.aspx?Ticket=f3048253-b818-4b6e-8d41-83185573964d\"", "content_type": "application/json", "status": 200 };
		}
		//error
		else if (restUrl == 'SSO/GetLoginTicket.aspx?ssoid=xyz@freshworks.com&Password={{password}}&CompanyID=54321') {
			return { "text": "\"INVALIDSSOID: Invalid SSO ID\"", "content_type": "application/json", "status": 200 };
		}
		else if (restUrl == 'API/requestAuthCodeSSO.aspx?ssoid=abc@freshworks.com&pwd={{password}}&company=123456') {
			return { "text": "\"OK\\n\\nAUTHCODE: xupdj17y1c7yztliv5qw7bs\"", "content_type": "application/json", "status": 200 };
		}
		else if (restUrl == 'API/requestPINCode.aspx?cfield0=Aaron&tracking0=INTEGRATIONS_LOGMEIN:1:1019732768:1:474cdeba011e2d53d4b98a&notechconsole=1&authcode= xupdj17y1c7yztliv5qw7bs') {
			return { "text": "\"OK\\n\\nPINCODE: 555333\"", "content_type": "application/json", "status": 200 };
		}
		else return {};
	});
  
	server.get(`https://${window.location.hostname}/integrations/office_calendar/meeting_timings`, () => {
		let startTime = moment(DEFAULT_START_TIME, DEF_TIME_FORMAT).toDate();
		let endTime = moment(DEFAULT_END_TIME, DEF_TIME_FORMAT).toDate();

		return {
			response: {
				meetingTimeSuggestions: [{
					meetingTimeSlot: {
						start: { dateTime: startTime },
						end: { dateTime: endTime }
					}
				}]
			}
		}
	});

	server.post('http://localhost.freshservice-dev.com/integrations/pivotal_tracker/update_config', () => {
		return {
			"pivotal_message": "success"
		}
	});
	  

	server.post(`https://${window.location.hostname}/integrations/office_calendar/schedule_meeting`, (schema, request) => {
		let bodyParam = JSON.parse(request.requestBody);

		return {
			response: {
				Attendees: [{
					EmailAddress: { Name: bodyParam.requester }
				}],
				start: { dateTime: bodyParam.start_time },
				end: { dateTime: bodyParam.end_time }
			}
		}
	});

	server.put(`https://${window.location.hostname}/integrations/logmein/update_pincode`, () => {
		return { status: "Success" }
	});

	server.post(`https://${window.location.hostname}/integrations/user_credentials`, () => {
		return true;
	});

	server.post('integrations/user_credentials?id=harvest', () => {
		return true;
	});

	server.get('api/_/application/sfb/widget', () => {
		return {
			widget_data: {
				app_info: {
					configs: {
						clientid: "c1abd9c0-c5e0-472e-9d38-7db965e0af9b",
						tenantid: "6cdfee3a-1922-41c3-8e74-f4ae694fae8a"
					}
				}
			}
		}
	});

	server.post('/time_entries', (schema ) => {
		let quickbooksRecord = A(schema.db.quickbooks)[0];
		return quickbooksRecord.quickbookTimeEntry;

	})

	server.post(`http://${window.location.hostname}/integrations/integrated_resources/create`, (schema, request) => {

		const payload = JSON.parse(request.requestBody);
		if (payload.application_id == 22) { //Every app has a particular application_id which is unique.We are using it from payload to identify the app data
			let quickbooksRecord = A(schema.db.quickbooks)[0];
			return quickbooksRecord.quickbooksIntegratedResources;
		} else if (payload.application_id == 27000000003) {
			let harvestRecord = A(schema.db.harvests)[0];
			return harvestRecord.harvestIntegratedResource;
		}

	});
	server.get(`http://${window.location.hostname}/integrations/integrated_resources/fetch_remote_integration_id`, () => {
		return {
			"status": "error"
		}
	})
}

import { getPaginatedDataFromArray} from '../helpers/paginate';

export default function workloadRoutes(server) {
	server.get('/api/_/workload/users/:userId/assignment-metrics', () => {
		return {
			"total": 40,
			"unplanned": 10,
			"overdue": 10
		};
	});

	server.get('/api/_/workload/entity-metrics', () => {
		return {
			changes: 10,
			problems: 10,
			project_tasks: 5,
			releases: 5,
			tasks: 10,
			tickets: 5
		};
	});

	server.get('/api/_/freshrelease/settings/fetch_project', () => {
		return {
			"body": {
				"project": {
					"id": 1,
					"name": "New application rollout (sample project)",
					"key": "NARSP",
					"description": null,
					"start_date": "2022-03-24T18:30:00.000Z",
					"end_date": "2022-05-26T18:29:59.000Z",
					"progress": {
						"todo": 13,
						"in_progress": 0,
						"done": 0
					},
					"created_at": "2022-03-25T10:28:10.000Z",
					"archived_at": null,
					"actual_start_date": null,
					"actual_end_date": null,
					"template_flag": false,
					"project_category": 1,
					"priority": "medium",
					"state": "Active",
					"status": "Yet to start",
					"owner_id": 1000000003,
					"user_ids": [
						1000000003,
						1000000004,
						1000000005
					]
				},
				"users": [
					{
						"id": 1000000003,
						"name": "Chris",
						"avatar_url": null,
						"email": "chris.blesson@freshworks.com",
						"account_admin": true,
						"confirmed": false,
						"status": 1,
						"user_type": 0,
						"time_zone": "Chennai",
						"default_workspace_id": null,
						"language": "en",
						"uuid": "427412052725816096",
						"access_level": 4,
						"fs_user_id": 34,
						"onboarding_flag": 0,
						"links": {
							"notification_settings": "/notification_settings"
						},
						"analytics_opt_in": true
					},
					{
						"id": 1000000003,
						"name": "Chris",
						"avatar_url": null,
						"email": "chris.blesson@freshworks.com",
						"account_admin": true,
						"confirmed": false,
						"status": 1,
						"user_type": 0,
						"time_zone": "Chennai",
						"default_workspace_id": null,
						"language": "en",
						"uuid": "427412052725816096",
						"access_level": 4,
						"fs_user_id": 34,
						"onboarding_flag": 0,
						"links": {
							"notification_settings": "/notification_settings"
						},
						"analytics_opt_in": true
					},
					{
						"id": 1000000004,
						"name": "System",
						"avatar_url": "https://s3.amazonaws.com/freshrelease-public-assets/system-user.png",
						"email": "system-no-reply@freshrelease.com",
						"account_admin": false,
						"confirmed": false,
						"status": 1,
						"user_type": 1,
						"time_zone": "Chennai",
						"default_workspace_id": null,
						"language": "en",
						"uuid": null,
						"access_level": 1,
						"fs_user_id": null,
						"onboarding_flag": 0,
						"links": {
							"notification_settings": "/notification_settings"
						},
						"analytics_opt_in": true
					},
					{
						"id": 1000000005,
						"name": "Chris",
						"avatar_url": null,
						"email": null,
						"account_admin": true,
						"confirmed": false,
						"status": 1,
						"user_type": 0,
						"time_zone": "Chennai",
						"default_workspace_id": null,
						"language": "en",
						"uuid": "427412052725816096",
						"access_level": 4,
						"fs_user_id": 34,
						"onboarding_flag": 0,
						"links": {
							"notification_settings": "/notification_settings"
						},
						"analytics_opt_in": true
					}
				]
			}
		}
	})

	server.get('/api/_/freshrelease/settings/suggest_assignees', () => {
		return {
			"status": 200,
			"body": {
				"users": [
					{
						"id": 1000000003,
						"name": "Chris",
						"email": "chris.blesson@freshworks.com",
						"avatar_url": null,
						"uuid": "427412052725816096",
						"fs_user_id": 34,
						"time_zone": "Chennai",
						"status": "unverified"
					},
					{
						"id": 1000000005,
						"name": "Chris",
						"email": null,
						"avatar_url": null,
						"uuid": "427412052725816096",
						"fs_user_id": 34,
						"time_zone": "Chennai",
						"status": "unverified"
					}
				],
				"meta": {
					"total": 2,
					"total_pages": 1,
					"page": 1
				}
			}
		}
	})
	server.get('/api/_/freshrelease/settings/suggest-priorities', () => {
		return {
			"priorities": [
				{
					"id": 1000000004,
					"name": "low",
					"label": "Low"
				},
				{
					"id": 1000000005,
					"name": "medium",
					"label": "Medium"
				},
				{
					"id": 1000000006,
					"name": "high",
					"label": "High"
				},
				{
					"id": 1000000007,
					"name": "urgent",
					"label": "Urgent"
				}
			],
			"meta": {
				"total": 4,
				"total_pages": 1,
				"page": 1
			}
		}
	})

	server.get("/api/_/freshrelease/settings/fetch_issue_priorities", () => {
		return {
			"status": 200,
			"body": {
				"priorities": [
					{
						"label": "Urgent",
						"description": "This is the description for Urgent",
						"id": 1000000007,
						"name": "urgent",
						"color": "#ff5959"
					},
					{
						"label": "High",
						"description": "This is the description for High",
						"id": 1000000006,
						"name": "high",
						"color": "#ffad1e"
					},
					{
						"label": "Medium",
						"description": "This is the description for Medium",
						"id": 1000000005,
						"name": "medium",
						"color": "#448ee1"
					},
					{
						"label": "Low",
						"description": "This is the description for Low",
						"id": 1000000004,
						"name": "low",
						"color": "#02b875"
					}
				]
			}
		}
	})

	server.get('/api/_/changes/:id', () => {
		return {
			change: {
				"agent_id": null,
				"group_id": 81,
				"priority": 1,
				"impact": 1,
				"status": 2,
				"risk": 1,
				"change_type": 1,
				"planned_start_date": "2022-05-19T05:30:00+05:30",
				"planned_end_date": "2022-06-06T00:15:00+05:30",
				"subject": "Test for Gannt udpate",
				"department_id": null,
				"category": null,
				"sub_category": null,
				"item_category": null,
				"description": "Test gannt\n",
				"planned_effort": "20h",
				"description_text": "Test gannt",
				"id": 8,
				"requester_id": 34,
				"approval_status": 4,
				"change_window_id": null,
				"created_at": "2022-05-14T17:33:02+05:30",
				"updated_at": "2022-06-15T16:27:33+05:30",
				"maintenance_window": {},
				"blackout_window": {},
				"assets": [],
				"human_display_id": "CHN-8",
				"status_name": "Planning",
				"priority_name": "Low",
				"custom_fields": {},
				"planning_fields": {
					"custom_fields": {}
				}
			}
		}
	})

	server.put("/api/_/changes/:id", async (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);
		return requestBody;
	});

	server.get('/api/_/workload/releases', (schema, request) => {
		if ('only' in request.queryParams) {
			return { response: { count: 5 } }
		}
		let releases = [
			{
			agent_id: 1,
			"agent": {
						"avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427412052725816096/image?variant=SMALL",
						"business_calendar": {
							"business_time_data": {
								"weekdays": [
									1,
									2,
									4,
									5
								],
								"working_hours": {
									"1": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"2": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"4": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"5": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									}
								},
								"fullweek": false
							},
							"holiday_data": [
								[
									"Jan 16",
									"Birthday of Martin Luther King Jr"
								],
								[
									"Feb 20",
									"Washington’s Birthday"
								],
								[
									"May 28",
									"Memorial Day"
								],
								[
									"Jul 04",
									"Independence Day"
								],
								[
									"Sep 03",
									"Labor Day"
								],
								[
									"Oct 08",
									"Columbus Day"
								],
								[
									"Nov 11",
									"Veterans Day"
								],
								[
									"Nov 22",
									"Thanksgiving Day"
								],
								[
									"Dec 25",
									"Christmas Day"
								],
								[
									"Jan 01",
									"New Year’s Day"
								]
							],
							"is_default": true,
							"name": "Default",
							"time_zone": "Chennai"
						},
						"email": "chris.blesson@freshworks.com",
						"id": 17,
						"name": "Chris Blesson",
						"time_zone": "Chennai"
					},
			display_id: 1,
			effort_per_day: 2,
			human_display_id: "REL-1",
			id: 86,
			is_editable: true,
			planned_effort: null,
			planned_end_date: new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),
			planned_start_date: new Date().toISOString(),
			priority: 1,
			status: 1,
			status_category: "open",
			subject: "This is release 1"
		}]
		return {
			releases,
			meta: {
				has_next: false,
				offset: 0
			}
		}
	});

	server.get('/api/_/workload/project-tasks', () => {
		return { "issues": [{ "id": 6, "key": "NARSP-6", "title": "Create and send an RFP to all vendors", "status_id": 1000000004, "priority_id": 1000000006, "owner_id": 1000000003, "start_date": new Date().toISOString(), "due_by": new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(), "fs_owner_id": 17, "status_category": "delayed", "is_editable": true, "effort": "2w", "issue_type_id": 1000000010, "fs_owner": { "avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427412052725816096/image?variant=SMALL", "business_calendar": { "business_time_data": { "weekdays": [1, 2, 4, 5], "working_hours": { "1": { "beginning_of_workday": "8:00 am", "end_of_workday": "5:00 pm" }, "2": { "beginning_of_workday": "8:00 am", "end_of_workday": "5:00 pm" }, "4": { "beginning_of_workday": "8:00 am", "end_of_workday": "5:00 pm" }, "5": { "beginning_of_workday": "8:00 am", "end_of_workday": "5:00 pm" } }, "fullweek": false }, "holiday_data": [["Jan 16", "Birthday of Martin Luther King Jr"], ["Feb 20", "Washington’s Birthday"], ["May 28", "Memorial Day"], ["Jul 04", "Independence Day"], ["Sep 03", "Labor Day"], ["Oct 08", "Columbus Day"], ["Nov 11", "Veterans Day"], ["Nov 22", "Thanksgiving Day"], ["Dec 25", "Christmas Day"], ["Jan 01", "New Year’s Day"]], "is_default": true, "name": "Default", "time_zone": "Chennai" }, "email": "chris.blesson@freshworks.com", "id": 17, "name": "Chris Blesson", "time_zone": "Chennai" } }], "issue_types": [{ "label": "Task", "description": "This is the description for Task", "id": 1000000010, "name": "task" }], "priorities": [{ "label": "High", "description": "This is the description for High", "id": 1000000006, "name": "high", "color": "#ffad1e" }], "statuses": [{ "label": "In Progress", "description": "This is the description for Open", "id": 1000000004, "name": "in_progress", "status_category_id": 2, "estimatable": true, "default": true, "removable": false }], "meta": { "has_next": false, "offset": 2 } }
	});

	server.get('/api/_/workload/tasks', () => {
		return {"tasks":[{"id":131,"display_id":54,"human_display_id":"TSK-54","title":"Ticket Task Inc 2","status":1,"status_category":"delayed","owner_id":17,"taskable_id":13,"taskable_display_id":8,"taskable_type":"Itil::Release","planned_start_date":new Date().toISOString(),"planned_end_date":new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),"due_date":"2022-07-07T22:30:00+05:30","planned_effort":"2h 30m","owner":{"avatar_url":"https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427412052725816096/image?variant=SMALL","business_calendar":{"business_time_data":{"weekdays":[1,2,4,5],"working_hours":{"1":{"beginning_of_workday":"8:00 am","end_of_workday":"5:00 pm"},"2":{"beginning_of_workday":"8:00 am","end_of_workday":"5:00 pm"},"4":{"beginning_of_workday":"8:00 am","end_of_workday":"5:00 pm"},"5":{"beginning_of_workday":"8:00 am","end_of_workday":"5:00 pm"}},"fullweek":false},"holiday_data":[["Jan 16","Birthday of Martin Luther King Jr"],["Feb 20","Washington’s Birthday"],["May 28","Memorial Day"],["Jul 04","Independence Day"],["Sep 03","Labor Day"],["Oct 08","Columbus Day"],["Nov 11","Veterans Day"],["Nov 22","Thanksgiving Day"],["Dec 25","Christmas Day"],["Jan 01","New Year’s Day"]],"is_default":true,"name":"Default","time_zone":"Chennai"},"email":"chris.blesson@freshworks.com","id":17,"name":"Chris Blesson","time_zone":"Chennai"},"is_editable":true},{"id":132,"display_id":55,"human_display_id":"TSK-55","title":"Ticket Task Inc 2","status":1,"status_category":"delayed","owner_id":17,"taskable_id":13,"taskable_display_id":8,"taskable_type":"Itil::Release","planned_start_date":"2022-06-19T23:16:18+05:30","planned_end_date":"2022-06-21T23:16:18+05:30","due_date":"2022-07-07T22:30:00+05:30","planned_effort":"2h 30m","owner":{"avatar_url":"https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427412052725816096/image?variant=SMALL","business_calendar":{"business_time_data":{"weekdays":[1,2,4,5],"working_hours":{"1":{"beginning_of_workday":"8:00 am","end_of_workday":"5:00 pm"},"2":{"beginning_of_workday":"8:00 am","end_of_workday":"5:00 pm"},"4":{"beginning_of_workday":"8:00 am","end_of_workday":"5:00 pm"},"5":{"beginning_of_workday":"8:00 am","end_of_workday":"5:00 pm"}},"fullweek":false},"holiday_data":[["Jan 16","Birthday of Martin Luther King Jr"],["Feb 20","Washington’s Birthday"],["May 28","Memorial Day"],["Jul 04","Independence Day"],["Sep 03","Labor Day"],["Oct 08","Columbus Day"],["Nov 11","Veterans Day"],["Nov 22","Thanksgiving Day"],["Dec 25","Christmas Day"],["Jan 01","New Year’s Day"]],"is_default":true,"name":"Default","time_zone":"Chennai"},"email":"chris.blesson@freshworks.com","id":17,"name":"Chris Blesson","time_zone":"Chennai"},"is_editable":true}],"meta":{"has_next":false,"offset":1}}
	});

	server.get('/api/_/workload/problems', () => {
		return {"problems":[{"id":11,"display_id":6,"human_display_id":"PRB-6","subject":"Enhancements problem","status":1,"priority":1,"status_category":"open","planned_start_date":new Date().toISOString(),"planned_end_date":new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),"due_by":"2022-10-23T14:00:00+05:30","planned_effort":"5h","agent_id":17,"is_editable":true,"agent": {
						"avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427412052725816096/image?variant=SMALL",
						"business_calendar": {
							"business_time_data": {
								"weekdays": [
									1,
									2,
									4,
									5
								],
								"working_hours": {
									"1": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"2": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"4": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"5": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									}
								},
								"fullweek": false
							},
							"holiday_data": [
								[
									"Jan 16",
									"Birthday of Martin Luther King Jr"
								],
								[
									"Feb 20",
									"Washington’s Birthday"
								],
								[
									"May 28",
									"Memorial Day"
								],
								[
									"Jul 04",
									"Independence Day"
								],
								[
									"Sep 03",
									"Labor Day"
								],
								[
									"Oct 08",
									"Columbus Day"
								],
								[
									"Nov 11",
									"Veterans Day"
								],
								[
									"Nov 22",
									"Thanksgiving Day"
								],
								[
									"Dec 25",
									"Christmas Day"
								],
								[
									"Jan 01",
									"New Year’s Day"
								]
							],
							"is_default": true,
							"name": "Default",
							"time_zone": "Chennai"
						},
						"email": "chris.blesson@freshworks.com",
						"id": 17,
						"name": "Chris Blesson",
						"time_zone": "Chennai"
					}}],"meta":{"has_next":false,"offset":0}}
	});


	server.get('/api/_/workload/tickets', (schema, request) => {
		let page = +(request.queryParams.offset/30) + 1;
		let per_page = +request.queryParams.per_page;
		let { data } = getPaginatedDataFromArray(schema.db.tickets, per_page, page);
		if ('only' in request.queryParams) {
			return {
				response: { count: schema.db.tickets.length }
			}
		}
		return {
			tickets: data,
			meta: {
				has_next: schema.db.tickets.length > page * 30,
				offset: 30
			}
		}
	})

	server.get('/api/_/workload/changes', (schema, request) => {
		if ('only' in request.queryParams) {
			return {
				response: { count: 6 }
			}
		}
		return {
			"changes": [
				{
					"id": 33,
					"display_id": 16,
					"human_display_id": "CHN-16",
					"subject": "Id neque dolorem deserunt nihil qui consectetur praesentium sunt.",
					"status": 1,
					"priority": 1,
					"status_category": "delayed",
					"planned_start_date": new Date().toISOString(),
					"planned_end_date": new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),
					"change_type": 1,
					"planned_effort": "100h",
					"agent_id": 17,
					"agent": {
						"avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427412052725816096/image?variant=SMALL",
						"business_calendar": {
							"business_time_data": {
								"weekdays": [
									1,
									2,
									4,
									5
								],
								"working_hours": {
									"1": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"2": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"4": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"5": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									}
								},
								"fullweek": false
							},
							"holiday_data": [
								[
									"Jan 16",
									"Birthday of Martin Luther King Jr"
								],
								[
									"Feb 20",
									"Washington’s Birthday"
								],
								[
									"May 28",
									"Memorial Day"
								],
								[
									"Jul 04",
									"Independence Day"
								],
								[
									"Sep 03",
									"Labor Day"
								],
								[
									"Oct 08",
									"Columbus Day"
								],
								[
									"Nov 11",
									"Veterans Day"
								],
								[
									"Nov 22",
									"Thanksgiving Day"
								],
								[
									"Dec 25",
									"Christmas Day"
								],
								[
									"Jan 01",
									"New Year’s Day"
								]
							],
							"is_default": true,
							"name": "Default",
							"time_zone": "Chennai"
						},
						"email": "chris.blesson@freshworks.com",
						"id": 17,
						"name": "Chris Blesson",
						"time_zone": "Chennai"
					},
					"is_editable": true
				},
				{
					"id": 34,
					"display_id": 17,
					"human_display_id": "CHN-17",
					"subject": "Et qui dolor quia autem et ea corrupti.",
					"status": 1,
					"priority": 1,
					"status_category": "delayed",
					"planned_start_date": new Date().toISOString(),
					"planned_end_date": new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),
					"change_type": 1,
					"planned_effort": "100h",
					"agent_id": 17,
					"agent": {
						"avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427412052725816096/image?variant=SMALL",
						"business_calendar": {
							"business_time_data": {
								"weekdays": [
									1,
									2,
									4,
									5
								],
								"working_hours": {
									"1": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"2": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"4": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"5": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									}
								},
								"fullweek": false
							},
							"holiday_data": [
								[
									"Jan 16",
									"Birthday of Martin Luther King Jr"
								],
								[
									"Feb 20",
									"Washington’s Birthday"
								],
								[
									"May 28",
									"Memorial Day"
								],
								[
									"Jul 04",
									"Independence Day"
								],
								[
									"Sep 03",
									"Labor Day"
								],
								[
									"Oct 08",
									"Columbus Day"
								],
								[
									"Nov 11",
									"Veterans Day"
								],
								[
									"Nov 22",
									"Thanksgiving Day"
								],
								[
									"Dec 25",
									"Christmas Day"
								],
								[
									"Jan 01",
									"New Year’s Day"
								]
							],
							"is_default": true,
							"name": "Default",
							"time_zone": "Chennai"
						},
						"email": "chris.blesson@freshworks.com",
						"id": 17,
						"name": "Chris Blesson",
						"time_zone": "Chennai"
					},
					"is_editable": true
				},
				{
					"id": 35,
					"display_id": 18,
					"human_display_id": "CHN-18",
					"subject": "Totam esse vel molestiae assumenda.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inv",
					"status": 1,
					"priority": 1,
					"status_category": "delayed",
					"planned_start_date": new Date().toISOString(),
					"planned_end_date": new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),
					"change_type": 1,
					"planned_effort": "100h",
					"agent_id": 17,
					"agent": {
						"avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427412052725816096/image?variant=SMALL",
						"business_calendar": {
							"business_time_data": {
								"weekdays": [
									1,
									2,
									4,
									5
								],
								"working_hours": {
									"1": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"2": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"4": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"5": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									}
								},
								"fullweek": false
							},
							"holiday_data": [
								[
									"Jan 16",
									"Birthday of Martin Luther King Jr"
								],
								[
									"Feb 20",
									"Washington’s Birthday"
								],
								[
									"May 28",
									"Memorial Day"
								],
								[
									"Jul 04",
									"Independence Day"
								],
								[
									"Sep 03",
									"Labor Day"
								],
								[
									"Oct 08",
									"Columbus Day"
								],
								[
									"Nov 11",
									"Veterans Day"
								],
								[
									"Nov 22",
									"Thanksgiving Day"
								],
								[
									"Dec 25",
									"Christmas Day"
								],
								[
									"Jan 01",
									"New Year’s Day"
								]
							],
							"is_default": true,
							"name": "Default",
							"time_zone": "Chennai"
						},
						"email": "chris.blesson@freshworks.com",
						"id": 17,
						"name": "Chris Blesson",
						"time_zone": "Chennai"
					},
					"is_editable": true
				},
				{
					"id": 36,
					"display_id": 19,
					"human_display_id": "CHN-19",
					"subject": "Totam esse vel molestiae assumenda.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inv",
					"status": 1,
					"priority": 1,
					"status_category": "delayed",
					"planned_start_date": new Date().toISOString(),
					"planned_end_date": new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),
					"change_type": 1,
					"planned_effort": "100h",
					"agent_id": 17,
					"agent": {
						"avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427412052725816096/image?variant=SMALL",
						"business_calendar": {
							"business_time_data": {
								"weekdays": [
									1,
									2,
									4,
									5
								],
								"working_hours": {
									"1": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"2": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"4": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"5": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									}
								},
								"fullweek": false
							},
							"holiday_data": [
								[
									"Jan 16",
									"Birthday of Martin Luther King Jr"
								],
								[
									"Feb 20",
									"Washington’s Birthday"
								],
								[
									"May 28",
									"Memorial Day"
								],
								[
									"Jul 04",
									"Independence Day"
								],
								[
									"Sep 03",
									"Labor Day"
								],
								[
									"Oct 08",
									"Columbus Day"
								],
								[
									"Nov 11",
									"Veterans Day"
								],
								[
									"Nov 22",
									"Thanksgiving Day"
								],
								[
									"Dec 25",
									"Christmas Day"
								],
								[
									"Jan 01",
									"New Year’s Day"
								]
							],
							"is_default": true,
							"name": "Default",
							"time_zone": "Chennai"
						},
						"email": "chris.blesson@freshworks.com",
						"id": 17,
						"name": "Chris Blesson",
						"time_zone": "Chennai"
					},
					"is_editable": true
				},
				{
					"id": 37,
					"display_id": 20,
					"human_display_id": "CHN-20",
					"subject": "Totam esse vel molestiae assumenda.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inv",
					"status": 1,
					"priority": 1,
					"status_category": "delayed",
					"planned_start_date": new Date().toISOString(),
					"planned_end_date": new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),
					"change_type": 1,
					"planned_effort": "100h",
					"agent_id": 17,
					"agent": {
						"avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427412052725816096/image?variant=SMALL",
						"business_calendar": {
							"business_time_data": {
								"weekdays": [
									1,
									2,
									4,
									5
								],
								"working_hours": {
									"1": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"2": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"4": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"5": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									}
								},
								"fullweek": false
							},
							"holiday_data": [
								[
									"Jan 16",
									"Birthday of Martin Luther King Jr"
								],
								[
									"Feb 20",
									"Washington’s Birthday"
								],
								[
									"May 28",
									"Memorial Day"
								],
								[
									"Jul 04",
									"Independence Day"
								],
								[
									"Sep 03",
									"Labor Day"
								],
								[
									"Oct 08",
									"Columbus Day"
								],
								[
									"Nov 11",
									"Veterans Day"
								],
								[
									"Nov 22",
									"Thanksgiving Day"
								],
								[
									"Dec 25",
									"Christmas Day"
								],
								[
									"Jan 01",
									"New Year’s Day"
								]
							],
							"is_default": true,
							"name": "Default",
							"time_zone": "Chennai"
						},
						"email": "chris.blesson@freshworks.com",
						"id": 17,
						"name": "Chris Blesson",
						"time_zone": "Chennai"
					},
					"is_editable": true
				},
				{
					"id": 38,
					"display_id": 21,
					"human_display_id": "CHN-21",
					"subject": "Totam esse vel molestiae assumenda.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inventore totam rerum natus cumque.Magnam inv",
					"status": 1,
					"priority": 1,
					"status_category": "delayed",
					"planned_start_date": new Date().toISOString(),
					"planned_end_date": new Date(new Date().getTime()+(5*24*60*60*1000)).toISOString(),
					"change_type": 1,
					"planned_effort": "100h",
					"agent_id": 17,
					"agent": {
						"avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427412052725816096/image?variant=SMALL",
						"business_calendar": {
							"business_time_data": {
								"weekdays": [
									1,
									2,
									4,
									5
								],
								"working_hours": {
									"1": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"2": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"4": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									},
									"5": {
										"beginning_of_workday": "8:00 am",
										"end_of_workday": "5:00 pm"
									}
								},
								"fullweek": false
							},
							"holiday_data": [
								[
									"Jan 16",
									"Birthday of Martin Luther King Jr"
								],
								[
									"Feb 20",
									"Washington’s Birthday"
								],
								[
									"May 28",
									"Memorial Day"
								],
								[
									"Jul 04",
									"Independence Day"
								],
								[
									"Sep 03",
									"Labor Day"
								],
								[
									"Oct 08",
									"Columbus Day"
								],
								[
									"Nov 11",
									"Veterans Day"
								],
								[
									"Nov 22",
									"Thanksgiving Day"
								],
								[
									"Dec 25",
									"Christmas Day"
								],
								[
									"Jan 01",
									"New Year’s Day"
								]
							],
							"is_default": true,
							"name": "Default",
							"time_zone": "Chennai"
						},
						"email": "chris.blesson@freshworks.com",
						"id": 17,
						"name": "Chris Blesson",
						"time_zone": "Chennai"
					},
					"is_editable": true
				}
			],
			"meta": {
				"has_next": false,
				"offset": 5
			}
		}
	});


	server.get('/api/_/work-schedules', () => {
		return { "work_schedules": [{ "id": 2, "name": "Default", "description": "Default WorkSchedule", "business_calendar_id": 7, "is_default": true, "created_at": "2022-12-07T14:20:09+05:30", "updated_at": "2022-12-07T14:20:09+05:30" }, { "id": 4, "name": "Custom work schedule", "description": null, "business_calendar_id": null, "is_default": false, "created_at": "2022-12-07T17:42:51+05:30", "updated_at": "2022-12-07T17:42:51+05:30" }, { "id": 5, "name": "Test work schedule..", "description": "Test work schedule", "business_calendar_id": 7, "is_default": false, "created_at": "2022-12-07T22:29:56+05:30", "updated_at": "2022-12-07T22:34:20+05:30" }] }
	});

	server.get('/api/_/work-schedules/:id', (schema, request) => {
		let payload = {
			"work_schedules": {
				"id": 3,
				"name": "Custom WOrk scheudle",
				"description": "Custom WorkSchedule",
				"business_calendar_id": null,
				"is_default": false,
				"created_at": "2022-12-07T14:20:09+05:30",
				"updated_at": "2022-12-07T14:20:09+05:30",
				"business_calendar": {
					"business_time_data": {
						"weekdays": [
							1,
							2,
							4,
							5
						],
						"working_hours": {
							"1": {
								"beginning_of_workday": "8:00 am",
								"end_of_workday": "5:00 pm"
							},
							"2": {
								"beginning_of_workday": "8:00 am",
								"end_of_workday": "5:00 pm"
							},
							"4": {
								"beginning_of_workday": "8:00 am",
								"end_of_workday": "5:00 pm"
							},
							"5": {
								"beginning_of_workday": "8:00 am",
								"end_of_workday": "5:00 pm"
							}
						},
						"fullweek": false
					},
					"holiday_data": [
						[
							"Jan 16",
							"Birthday of Martin Luther King Jr"
						],
						[
							"Feb 20",
							"Washington’s Birthday"
						],
						[
							"May 28",
							"Memorial Day"
						],
						[
							"Jul 04",
							"Independence Day"
						],
						[
							"Sep 03",
							"Labor Day"
						],
						[
							"Oct 08",
							"Columbus Day"
						],
						[
							"Nov 11",
							"Veterans Day"
						],
						[
							"Nov 22",
							"Thanksgiving Day"
						],
						[
							"Dec 25",
							"Christmas Day"
						],
						[
							"Jan 01",
							"New Year’s Day"
						]
					],
					"is_default": true,
					"name": "Default",
					"time_zone": "Chennai"
				}
			}
		};
		if (request.params.id === '2') {
			payload = {
			"work_schedules": {
				"id": 2,
				"name": "Default",
				"description": "Default WorkSchedule",
				"business_calendar_id": 7,
				"is_default": true,
				"created_at": "2022-12-07T14:20:09+05:30",
				"updated_at": "2022-12-07T14:20:09+05:30",
				"business_calendar": {
					"business_time_data": {
						"weekdays": [
							1,
							2,
							4,
							5
						],
						"working_hours": {
							"1": {
								"beginning_of_workday": "8:00 am",
								"end_of_workday": "5:00 pm"
							},
							"2": {
								"beginning_of_workday": "8:00 am",
								"end_of_workday": "5:00 pm"
							},
							"4": {
								"beginning_of_workday": "8:00 am",
								"end_of_workday": "5:00 pm"
							},
							"5": {
								"beginning_of_workday": "8:00 am",
								"end_of_workday": "5:00 pm"
							}
						},
						"fullweek": false
					},
					"holiday_data": [
						[
							"Jan 16",
							"Birthday of Martin Luther King Jr"
						],
						[
							"Feb 20",
							"Washington’s Birthday"
						],
						[
							"May 28",
							"Memorial Day"
						],
						[
							"Jul 04",
							"Independence Day"
						],
						[
							"Sep 03",
							"Labor Day"
						],
						[
							"Oct 08",
							"Columbus Day"
						],
						[
							"Nov 11",
							"Veterans Day"
						],
						[
							"Nov 22",
							"Thanksgiving Day"
						],
						[
							"Dec 25",
							"Christmas Day"
						],
						[
							"Jan 01",
							"New Year’s Day"
						]
					],
					"is_default": true,
					"name": "Default",
					"time_zone": "Chennai"
				}
			}
		}
		}
		else if (request.params.id === '4') {
			payload = {
				"work_schedules": {
					"id": 4,
					"name": "Custom WOrk scheudle",
					"description": "Custom WorkSchedule",
					"business_calendar_id": 7,
					"is_default": false,
					"created_at": "2022-12-07T14:20:09+05:30",
					"updated_at": "2022-12-07T14:20:09+05:30",
					"business_calendar": {
						"business_time_data": {
							"weekdays": [
								1,
								2,
								4,
								5
							],
							"working_hours": {
								"1": {
									"beginning_of_workday": "8:00 am",
									"end_of_workday": "5:00 pm"
								},
								"2": {
									"beginning_of_workday": "8:00 am",
									"end_of_workday": "5:00 pm"
								},
								"4": {
									"beginning_of_workday": "8:00 am",
									"end_of_workday": "5:00 pm"
								},
								"5": {
									"beginning_of_workday": "8:00 am",
									"end_of_workday": "5:00 pm"
								}
							},
							"fullweek": false
						},
						"holiday_data": [
							[
								"Jan 16",
								"Birthday of Martin Luther King Jr"
							],
							[
								"Feb 20",
								"Washington’s Birthday"
							],
							[
								"May 28",
								"Memorial Day"
							],
							[
								"Jul 04",
								"Independence Day"
							],
							[
								"Sep 03",
								"Labor Day"
							],
							[
								"Oct 08",
								"Columbus Day"
							],
							[
								"Nov 11",
								"Veterans Day"
							],
							[
								"Nov 22",
								"Thanksgiving Day"
							],
							[
								"Dec 25",
								"Christmas Day"
							],
							[
								"Jan 01",
								"New Year’s Day"
							]
						],
						"is_default": true,
						"name": "Default",
						"time_zone": "Chennai"
					}
				}
			}
		}
		return payload;
	})

	server.delete('/api/_/work-schedules/:id', ()=> {
		return true;
	})
	server.put('/api/_/work-schedules/:id', ()=> {
		return true;
	})

	server.get('/api/_/business_hours', () => {
		return {
			"business_hours": [
				{
					"created_at": "2022-03-25T15:52:57+05:30",
					"description": "Default Business Calendar",
					"id": 7,
					"is_default": true,
					"list_of_holidays": [
						{
							"holiday_date": "--01-16",
							"holiday_name": "Birthday of Martin Luther King Jr"
						},
						{
							"holiday_date": "--02-20",
							"holiday_name": "Washington’s Birthday"
						},
						{
							"holiday_date": "--05-28",
							"holiday_name": "Memorial Day"
						},
						{
							"holiday_date": "--07-04",
							"holiday_name": "Independence Day"
						},
						{
							"holiday_date": "--09-03",
							"holiday_name": "Labor Day"
						},
						{
							"holiday_date": "--10-08",
							"holiday_name": "Columbus Day"
						},
						{
							"holiday_date": "--11-11",
							"holiday_name": "Veterans Day"
						},
						{
							"holiday_date": "--11-22",
							"holiday_name": "Thanksgiving Day"
						},
						{
							"holiday_date": "--12-25",
							"holiday_name": "Christmas Day"
						},
						{
							"holiday_date": "--01-01",
							"holiday_name": "New Year’s Day"
						}
					],
					"name": "Default",
					"service_desk_hours": {
						"monday": {
							"beginning_of_workday": "08:00",
							"end_of_workday": "17:30"
						},
						"tuesday": {
							"beginning_of_workday": "08:00",
							"end_of_workday": "17:00"
						},
						"thursday": {
							"beginning_of_workday": "08:00",
							"end_of_workday": "17:00"
						},
						"friday": {
							"beginning_of_workday": "08:00",
							"end_of_workday": "17:00"
						}
					},
					"time_zone": "Chennai",
					"updated_at": "2022-06-15T16:38:17+05:30"
				}
			]
		}
	})

	server.get('/api/_/work-schedules/2/members?page=1&per_page=30&type=agents', () => {
		return {
			"members": [
				{
					"email": "chris.blesson@freshworks.com",
					"id": 34,
					"name": "Chris Blesson"
				},
				{
					"email": "agent1@gmail.comm",
					"id": 41,
					"name": "agent one"
				},
				{
					"email": "agent2@gmail.com",
					"id": 42,
					"name": "agent two"
				},
				{
					"email": "agent3@gmail.com",
					"id": 43,
					"name": "agent three"
				},
				{
					"email": "agent4@gmail.com",
					"id": 44,
					"name": "agent four"
				},
				{
					"email": "agent5@gmail.com",
					"id": 45,
					"name": "agent five"
				},
				{
					"email": "agent6@gmail.com",
					"id": 46,
					"name": "agent six"
				},
				{
					"email": "agent7@gmail.com",
					"id": 47,
					"name": "agent seven"
				},
				{
					"email": "agent9@gmail.com",
					"id": 49,
					"name": "agent nine"
				},
				{
					"email": "agent10@gmail.com",
					"id": 50,
					"name": "agent ten"
				},
				{
					"email": "agent11@gmail.com",
					"id": 51,
					"name": "agent eleven"
				},
				{
					"email": "agent12@gmail.com",
					"id": 52,
					"name": "agent twelve"
				},
				{
					"email": "agent13@gmail.com",
					"id": 53,
					"name": "agent thirteen"
				},
				{
					"email": "agent14@gmail.com",
					"id": 54,
					"name": "agent fourteen"
				},
				{
					"email": "agent15@gmail.com",
					"id": 55,
					"name": "agent fifteen"
				},
				{
					"email": "agent16@gmail.com",
					"id": 56,
					"name": "agent sixteen"
				},
				{
					"email": "agent17@gmail.com",
					"id": 57,
					"name": "agent seventeen"
				},
				{
					"email": "agent18@gmail.com",
					"id": 58,
					"name": "agent eighteen"
				},
				{
					"email": "agent19@gmail.com",
					"id": 59,
					"name": "agent nineteen"
				},
				{
					"email": "agent20@gmail.com",
					"id": 60,
					"name": "agent twenty"
				},
				{
					"email": "agent21@gmail.com",
					"id": 61,
					"name": "agent twentyone"
				},
				{
					"email": "agent22@gmail.com",
					"id": 62,
					"name": "agent twentytwo"
				},
				{
					"email": "agent23@gmail.com",
					"id": 63,
					"name": "agent twentythree"
				}
			],
			"meta": {
				"total_pages": 1,
				"total": 25,
				"page": 1
			}
		}
	})

	server.get('/api/_/work-schedules/:id/members?page=1&per_page=30&type=pm-requesters', () => {
		return {
			"members": [
				{
					"email": "user1@gmail.com",
					"id": 39,
					"name": "user one"
				},
				{
					"email": "chrisblesson@freshworks.com",
					"id": 96,
					"name": "Chrisblesson"
				}
			],
			"meta": {
				"total_pages": 1,
				"total": 2,
				"page": 1
			}
		}
	})

	server.get('/api/_/search/autocomplete/pm-requesters', () => {
		return {
			"requesters": [
				{
					"id": 40,
					"name": "User2",
					"email": "user2@gmail.com",
					"phone": null,
					"mobile": null
				},
				{
					"id": 99,
					"name": "Chris Blesson inactive user",
					"email": "chrisblesson2598@gmail.com",
					"phone": null,
					"mobile": null
				}
			]
		}
	})

	server.patch('admin/task_automators/:id/activate_deactivate', () => {
		return {
			"workflow": {
				"description": "This workflow sets the planned start date to the time the first agent is assigned to the task and the planned end date to the due date.",
				"first_workflow": false,
				"id": 164,
				"module_id": 6,
				"module_type": "ittask",
				"name": "Set default values for the planned start date (Ticket) (Ticket) (Problem) (Problem) (Change)",
				"parent_id": null,
				"position": 5,
				"status": 1
			}
		}
	})

	server.patch('admin/ticket_automators/:id/activate_deactivate', () => {
		return {
			"workflow": {
				"description": "This workflow sets the planned start date to the time the first agent is assigned to the ticket and the planned end date to the due date.",
				"first_workflow": false,
				"id": 165,
				"module_id": 6,
				"module_type": "ticket",
				"name": "Set default values for the planned start date (Ticket)",
				"parent_id": null,
				"position": 1,
				"status": 1
			}
		}
	})

	server.post('admin/problem_automators/create-workload-workflow', () => {
		return {
			"workflow": {
				"description": "This workflow sets the planned start date to the time the first agent is assigned to the problem and the planned end date to the due date.",
				"first_workflow": false,
				"id": 168,
				"module_id": 2,
				"module_type": "problem",
				"name": "Workload - Set default values for planned start and end dates",
				"parent_id": null,
				"position": null,
				"status": 3
			}
		}
	})

	server.post('admin/task_automators/create-workload-workflow', () => {
		return {
			"workflow": {
				"description": "This workflow sets the planned start date to the time the first agent is assigned to the task and the planned end date to the due date.",
				"first_workflow": false,
				"id": 169,
				"module_id": 6,
				"module_type": "ittask",
				"name": "Workload - Set default values for planned start and end dates",
				"parent_id": null,
				"position": null,
				"status": 3
			}
		}
	})
}

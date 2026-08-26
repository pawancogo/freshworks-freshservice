export default [{
	"activities": [{
		"type": "alert_create",
		"actor": {
			"name": "System",
			"id": 0,
			"type": 0
		},
		"timestamp": 1618204288729,
		"child_actions": [],
		"changes": {
			"status": [{
				"id": 0,
				"name": null
			}, {
				"id": 1,
				"name": "open"
			}]
		},
		"meta_info": {}
	}, {
		"type": "alert_rule_execution",
		"actor": {
			"id": 0,
			"name": "System",
			"type": 0
		},
		"timestamp": 1618204290227,
		"child_actions": [{
			"type": "alert_incident_association",
			"actor": {
				"name": "Default Rule",
				"id": 41,
				"type": 2
			},
			"timestamp": 1618204290227,
			"child_actions": [],
			"changes": {
				"incident_id": [null, "10"],
				"incident_ref_id": [null, 23],
				"incident_human_display_id": [null , "#INC-10"]
			},
			"meta_info": {}
		}],
		"changes": {},
		"meta_info": {
			"alert_rule": {
				"id": 41,
				"name": "Default Rule"
			}
		}
	}, {
		"type": "alert_status_change",
		"actor": {
			"id": 3,
			"name": "Alex",
			"type": 1
		},
		"changes": {
			"status": [
				{
					"id": 2,
					"name": "resolved"
				},
				{
					"id": 3,
					"name": "reopen"
				}
			]
		},
		"timestamp": 1618323249703,
		"child_actions": [
			{
				"type": "alert_acknowledge_change",
				"actor": {
					"id": 0,
					"name": "System",
					"type": 0
				},
				"timestamp": 1618323249703,
				"changes": {
					"acknowledged_by": [
						12345,
						null
					]
				},
				"child_actions": [],
				"meta_info": {}
			}
		],
		"meta_info": {}
	}, {
		"type": "alert_status_change",
		"actor": {
			"name": "Thamaraiselvan",
			"id": 18,
			"type": 1
		},
		"timestamp": 1618323140665,
		"child_actions": [],
		"changes": {
			"status": [{
				"id": 1,
				"name": "open"
			}, {
				"id": 2,
				"name": "resolved"
			}]
		},
		"meta_info": {}
	}, {
		"type": "alert_acknowledge_change",
		"actor": {
			"name": "Thamaraiselvan",
			"id": 18,
			"type": 1
		},
		"timestamp": 1618323239703,
		"child_actions": [],
		"changes": {
			"acknowledged_by": [null, 18]
		},
		"meta_info": {}
	}, {
		"type": "alert_note_update",
		"actor": {
			"name": "Thamaraiselvan",
			"id": 18,
			"type": 1
		},
		"timestamp": 1618327182676,
		"child_actions": [],
		"changes": {},
		"meta_info": {
			"alert_note": {
				"id": 159
			}
		}
	}, {
		"type": "alert_note_create",
		"actor": {
			"name": "Freddy",
			"id": 0,
			"type": 101
		},
		"timestamp": 1618327207051,
		"child_actions": [],
		"changes": {},
		"meta_info": {
			"alert_note": {
				"id": 160
			}
		}
	}, {
		"type": "alert_note_destroy",
		"actor": {
			"name": "Thamaraiselvan",
			"id": 18,
			"type": 1
		},
		"timestamp": 1618327213701,
		"child_actions": [],
		"changes": {},
		"meta_info": {
			"alert_note": {
				"id": 160
			}
		}
	},
	{
		"type": "alert_automator_execution",
		"actor": {
				"id": 0,
				"name": "System",
				"type": 0
		},
		"changes": {},
		"meta_info": {
				"workflow": {
						"id": 1,
						"name": "Alert Workflow",
						"workspace_id": 2,
						"properties": {
								"current_event_name": "Alert is raised",
								"waiting_event_names": ["Web Request Response Event", "Timer Event"]
						}
				}
		},
		"timestamp": 1618204288730,
		"child_actions": [
				{
						"type": "alert_status_change",
						"actor": {
								"id": 0,
								"name": "System",
								"type": 20
						},
						"timestamp": 1618204288730,
						"child_actions": [],
						"changes": {
								"status": [
										{
												"id": 1,
												"name": "open"
										},
										{
												"id": 2,
												"name": "resolved"
										}
								]
						},
						"meta_info": {}
				},
				{
						"type": "alert_acknowledge_change",
						"actor": {
								"id": 0,
								"name": "System",
								"type": 20
						},
						"child_actions": [],
						"changes": {
								"acknowledged_by": [
										null,
										12345
								]
						},
						"meta_info": {},
						"timestamp": 1618204288730
				},
				{
						"type": "alert_incident_association",
						"actor": {
								"id": 0,
								"name": "System",
								"type": 20
						},
						"child_actions": [],
						"timestamp": 1618204288730,
						"changes": {
								"incident_id": 33,
								"incident_display_id": [
										null,
										58
								],
								"incident_human_display_id": [
										null,
										"INC-58"
								]
						},
						"meta_info": {}
				},
				{
						"type": "alert_incident_updation",
						"actor": {
								"id": 0,
								"name": "System",
								"type": 20
						},
						"child_actions": [],
						"timestamp": 1618204288730,
						"changes": {
								"incident_id": 33,
								"incident_display_id": [
										null,
										58
								],
								"incident_human_display_id": [
										null,
										"INC-58"
								]
						},
						"meta_info": {}
				},
				{
						"type": "alert_note_create",
						"actor": {
								"id": 0,
								"name": "System",
								"type": 20
						},
						"child_actions": [],
						"timestamp": 1618204288730,
						"changes": {},
						"meta_info": {
								"alert_notes": [
										{}
								]
						}
				},
				{
						"type": "web_request_triggered",
						"actor": {
								"id": 0,
								"name": "System",
								"type": 20
						},
						"child_actions": [],
						"timestamp": 1618204288730,
						"changes": {},
						"meta_info": {
								"web_request": {
										"node_name": "Webhook"
								}
						}
				},
				{
						"type": "timer_triggered",
						"actor": {
								"id": 0,
								"name": "System",
								"type": 20
						},
						"child_actions": [],
						"timestamp": 1618204288730,
						"changes": {},
						"meta_info": {
								"timer": {
										"resume_time": "2021-03-20T00:41:21Z"
								}
						}
				},
				{
				"type": "send_email_triggered",
				"actor": {
						"id": 0,
						"name": "System",
						"type": 20
				},
				"child_actions": [],
				"timestamp": 1618204288730,
				"changes": {},
				"meta_info": {
						"send_email": {
								"email_from": 1,
								"email_to": {
									"user_ids": [4,5],
									"external_emails": 'default@sample.com'
								}
						}
				}
			},
			{
				"type": "alert_suppressed_change",
				"actor": {
					"id": 0,
					"name": "System",
					"type": 0
				},
				"timestamp": 1618204268730,
				"child_actions": [],
				"changes": {
					"suppressed": [
						null,
						{
							"value": true,
							"type": 2,
							"by": 83233,
							"at": "2024-08-30T11:55:21Z"
						}
					]
				},
			}
		]
	}, {
		"type": "alert_unsuppressed_change",
		"actor": {
			"name": "Gnanavinay",
			"id": 18,
			"type": 1
		},
		"child_actions": [],
		"timestamp": 1618204284630,
		"changes": {
			"suppressed": [
				{
					"at": "2024-08-06T06:54:21Z",
					"type": 1,
					"by": 18,
					"value": true
				},
				{
					"at": "2024-08-06T06:57:57Z",
					"type": 1,
					"by": 18,
					"value": false,
				}
			]
		},
		"meta_info": {}
	},{
		"type": "alert_suppressed_change",
		"actor": {
			"name": "Gnanavinay",
			"id": 18,
			"type": 1
		},
		"child_actions": [],
		"timestamp": 1618204284930,
		"changes": {
			"suppressed": [
				{
					"at": "2024-08-06T06:54:21Z",
					"type": 1,
					"by": 18,
					"value": false
				},
				{
					"value": true,
					"type": 1,
					"by": 18,
					"at": "2024-08-06T06:57:57Z"
				}
			]
		},
		"meta_info": {}
	}, {
		"type": "alert_suppressed_change",
		"actor": {
			"name": "System",
			"id": 0,
			"type": 0
		},
		"child_actions": [],
		"timestamp": 1608203282830,
		"changes": {
			"suppressed": [
				{
					"at": "2024-08-06T06:54:21Z",
					"type": 1,
					"by": 18,
					"value": false
				},
				{
					"value": true,
					"type": 3,
					"by": 18,
					"at": "2024-08-06T06:57:57Z"
				}
			]
		},
		"meta_info": {
			"maintenance_window": {
				"id": 2,
				"name": "Change MW 2"
			},
			asset: {
				"id": 2,
			}
		}
	},
	{
		"type": "alert_suppressed_change",
		"actor": {
			"name": "System",
			"id": 0,
			"type": 0
		},
		"child_actions": [],
		"timestamp": 1608203282830,
		"changes": {
			"suppressed": [
				{
					"at": "2024-08-06T06:54:21Z",
					"type": 1,
					"by": 18,
					"value": false
				},
				{
					"value": true,
					"type": 3,
					"by": 18,
					"at": "2024-08-06T06:57:57Z"
				}
			]
		},
		"meta_info": {
			"maintenance_window": {
				"id": 2,
				"name": "Change MW 2"
			}
		}
	},
	{
		"type": "alert_create",
		"actor": {
			"name": "System",
			"id": 0,
			"type": 0
		},
		"timestamp": 1608203100000,
		"child_actions": [
			{
				"type": "alert_suppressed_change",
				"actor": {
					"name": "System",
					"id": 0,
					"type": 0
				},
				"child_actions": [],
				"timestamp": 1608203100000,
				"changes": {
					"suppressed": [
						{
							"at": "2024-08-06T06:54:21Z",
							"type": 1,
							"by": 18,
							"value": false
						},
						{
							"value": true,
							"type": 3,
							"by": 18,
							"at": "2024-08-06T06:57:57Z"
						}
					]
				},
				"meta_info": {
					"maintenance_window": {
						"id": 2,
						"name": "Change MW 2"
					},
					"asset": {
						"id": 2
					}
				}
			}
		],
		"changes": {
			"status": [{
				"id": 0,
				"name": null
			}, {
				"id": 1,
				"name": "open"
			}]
		},
		"meta_info": {}
	}
],
	"meta": {
		"start_token": "",
		"current_page": 1
	}
}]

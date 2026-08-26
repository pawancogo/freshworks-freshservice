const CONDITIONS_IN_REDIS_CACHE_TICKETS = {
	"conditions": [
    {
        "value": "Incident",
        "conditionName": "is",
        "conditionalField": "choicelist_single",
        "fieldName": "ticket_type"
    },
    {
        "value": {
            "id": 1,
            "value": "Support Team"
        },
        "conditionName": "is",
        "conditionalField": "autocomplete",
        "fieldName": "department_id",
				"url": "search/autocomplete/departments?taggable_type=Helpdesk::Ticket"
    },
    {
        "value": {
					"id": "support@freshservice.com",
					"value": "Support",
					"user_id": "1"
			},
        "conditionName": "is",
        "conditionalField": "autocomplete",
        "fieldName": "responder_id",
				"url": "search/autocomplete/agents?taggable_type=Helpdesk::Ticket"
    },
    {
        "value": [
            "5"
        ],
        "conditionName": "is_in",
        "conditionalField": "choicelist",
        "fieldName": "status"
    },
    {
        "value": "3",
        "conditionName": "is_in",
        "conditionalField": "choicelist_single",
        "fieldName": "urgency"
    }
	],
	"source_workspace_id": "2",
	"target_workspace_id": "12",
	"module": "ticket"
}

const CONDITIONS_IN_REDIS_CACHE_TASKS = {
    conditions: [
        {
            "value": "5",
            "conditionName": "is",
            "conditionalField": "choicelist_single",
            "fieldName": "taskable_type"
        }
    ],
    "source_workspace_id": "2",
	"target_workspace_id": "12",
	"module": "ticket"
}

export { CONDITIONS_IN_REDIS_CACHE_TICKETS, CONDITIONS_IN_REDIS_CACHE_TASKS }

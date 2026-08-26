const JOURNEY_REQUEST_FILTERS = [
  {
    "id": "in_progress",
    "name": "In-progress Journey Requests",
    "default": true
  },
  {
    "id": "my_in_progress",
    "name": "My In-progress Journey Requests",
    "default": true
  },
  {
    "id": "all",
    "name": "All Journey Requests",
    "default": true
  },
  {
    "id": "completed",
    "name": "Completed Journey Requests",
    "default": true
  },
  {
    "id": "my_completed",
    "name": "My Completed Journey Requests",
    "default": true
  },
  {
    "id": 42577,
    "name": "Custom Completed Journey Requests",
    "default": false,
    "workspace_meta": null
  },
  {
    "id": 42578,
    "name": "Custom In-progress Journey Requests",
    "default": false,
    "workspace_meta": null
  }
];

const JOURNEY_REQUEST_ACTIVITY_FILTERS = [
  {
    "id": "all_activities",
    "name": "All Activities",
    "default": true,
    "sub_module_type": "Journeys::JourneyRequestActivity"
  },
  {
    "id": "in_progress_activities",
    "name": "In-progress Activities",
    "default": true,
    "sub_module_type": "Journeys::JourneyRequestActivity"
  },
  {
    "id": "overdue_activities",
    "name": "Overdue Activities",
    "default": true,
    "sub_module_type": "Journeys::JourneyRequestActivity"
  },
  {
    "id": "near_due_date_activities",
    "name": "Almost Due Activities",
    "default": true,
    "sub_module_type": "Journeys::JourneyRequestActivity"
  },
  {
    "id": 42698,
    "name": "custom filter",
    "default": false,
    "sub_module_type": "Journeys::JourneyRequestActivity",
    "workspace_meta": null
  },
];

const JOURNEY_REQUEST_CATEGORIES = [
  {
    "value": "status",
    "name": "Status",
    "default": true
  },
  {
    "value": "type",
    "name": "Journey type",
    "default": true
  },
  {
    "value": "requester_id",
    "name": "Requester",
    "default": true
  },
  {
    "value": "owner_id",
    "name": "Journey request owner",
    "default": true
  }
]

const JOURNEY_REQUEST_ACTIVITY_CATEGORIES = [
  {
    "value": "journey_request_status",
    "name": "Journey Request Status",
    "default": true,
    "type": "Journeys::JourneyRequestActivity",
    "options": {
      "column_name": "journeyrequest.status"
    }
  },
  {
    "value": "status",
    "name": "Activity Status",
    "default": true,
    "type": "Journeys::JourneyRequestActivity"
  },
  {
    "value": "journey_request_type",
    "name": "Journey type",
    "default": true,
    "type": "Journeys::JourneyRequestActivity",
    "options": {
      "column_name": "journeyrequest.type"
    }
  },
  {
    "value": "type",
    "name": "Activity Type",
    "default": true,
    "type": "Journeys::JourneyRequestActivity"
  },
  {
    "value": "assignee_id",
    "name": "Assigned to",
    "default": true,
    "type": "Journeys::JourneyRequestActivity"
  }
]

const widgetFormData = {
	scorecard: {
    category: [],
		filters: [
      ...JOURNEY_REQUEST_FILTERS,
      ...JOURNEY_REQUEST_ACTIVITY_FILTERS
    ],
    groups: [],
    sub_filters: [],
	},
  barchart: {
    category: [
      ...JOURNEY_REQUEST_CATEGORIES,
      ...JOURNEY_REQUEST_ACTIVITY_CATEGORIES
    ],
    filters: [
      ...JOURNEY_REQUEST_FILTERS,
      ...JOURNEY_REQUEST_ACTIVITY_FILTERS
    ],
    groups: [],
    sub_filters: [],
  },
  piechart: {
    category: [
      ...JOURNEY_REQUEST_CATEGORIES,
      ...JOURNEY_REQUEST_ACTIVITY_CATEGORIES
    ],
    filters: [
      ...JOURNEY_REQUEST_FILTERS,
      ...JOURNEY_REQUEST_ACTIVITY_FILTERS
    ],
  }
}

// Widget data for Inprogress journey activities
const DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA = [
  {
      "id": 37945,
      "widget_data": {
          "module_url": "/a/journeys/activities/view/",
          "count": 25
      }
  },
  {
      "id": 37971,
      "widget_data": {
          "filter_type": "in_progress_activities",
          "category_type": "status",
          "category_label": "Activity Status",
          "options": null,
          "items_count": 25,
          "module_url": "/a/journeys/activities/view/",
          "module_type": "journeys",
          "chart_details": [
              {
                  "id": 1,
                  "count": 25,
                  "label": "In progress"
              },
              {
                  "id": 2,
                  "count": 3,
                  "label": "Completed"
              },
              {
                  "id": 4,
                  "count": 1,
                  "label": "Skipped"
              },
              {
                  "id": 7,
                  "count": 1,
                  "label": "Failed"
              },
              {
                  "id": 3,
                  "count": 0,
                  "label": "Skipping in progress"
              },
              {
                  "id": 5,
                  "count": 0,
                  "label": "Cancellation in progress"
              },
              {
                  "id": 0,
                  "count": 0,
                  "label": "To be initiated"
              },
              {
                  "id": 6,
                  "count": 0,
                  "label": "Canceled"
              }
          ]
      }
  },
  {
      "id": 37947,
      "widget_data": {
          "filter_type": "in_progress_activities",
          "category_type": "type",
          "category_label": "Activity Type",
          "options": null,
          "items_count": 25,
          "module_url": "/a/journeys/activities/view/",
          "module_type": "journeys",
          "chart_details": [
              {
                  "id": 0,
                  "count": 6,
                  "label": "Ticket"
              },
              {
                  "id": 1,
                  "count": 15,
                  "label": "Simple task"
              },
              {
                  "id": 2,
                  "count": 4,
                  "label": "Form task"
              },
              {
                  "id": 3,
                  "count": 0,
                  "label": "Email"
              }
          ]
      }
  }
]

const CUSTOM_JOURNEY_ACTIVITIES_WIDGET_DATA = [
  {
    "id": 40301,
    "widget_data": {
        "module_url": "/a/journeys/activities/view/",
        "count": 135
    }
  },
  {
    "id": 40302,
    "widget_data": {
        "filter_type": "all_activities",
        "category_type": "journey_request_type",
        "category_label": "Journey type",
        "options": {
            "column_name": "journeyrequest.type"
        },
        "items_count": 135,
        "module_url": "/a/journeys/activities/view/",
        "module_type": "journeys",
        "chart_details": [
            {
                "id": 1,
                "count": 108,
                "label": "Onboarding"
            },
            {
                "id": 3,
                "count": 16,
                "label": "Crossboarding"
            },
            {
                "id": 4,
                "count": 11,
                "label": "Leaves"
            },
            {
                "id": 2,
                "count": 0,
                "label": "Offboarding"
            },
            {
                "id": 5,
                "count": 0,
                "label": "Purchase order"
            },
            {
                "id": 7,
                "count": 0,
                "label": "Accounts receivable"
            },
            {
                "id": 8,
                "count": 0,
                "label": "Maintenance requests"
            },
            {
                "id": 9,
                "count": 0,
                "label": "Space planning"
            },
            {
                "id": 10,
                "count": 0,
                "label": "Asset tracking"
            },
            {
                "id": 11,
                "count": 0,
                "label": "Contract approvals"
            },
            {
                "id": 12,
                "count": 0,
                "label": "Policy updates"
            },
            {
                "id": 13,
                "count": 0,
                "label": "Compliance checks"
            },
            {
                "id": 14,
                "count": 0,
                "label": "Others"
            }
        ]
    }
  },
  {
    "id": 40304,
    "widget_data": {
        "filter_type": "all_activities",
        "category_type": "journey_request_status",
        "category_label": "Journey Request Status",
        "options": {
            "column_name": "journeyrequest.status"
        },
        "items_count": 135,
        "module_url": "/a/journeys/activities/view/",
        "module_type": "journeys",
        "chart_details": [
            {
                "id": 1,
                "count": 30,
                "label": "In progress"
            },
            {
                "id": 2,
                "count": 12,
                "label": "Completed"
            },
            {
                "id": 3,
                "count": 5,
                "label": "Failed"
            },
            {
                "id": 5,
                "count": 88,
                "label": "Canceled"
            },
            {
                "id": 0,
                "count": 0,
                "label": "Initiated"
            },
            {
                "id": 4,
                "count": 0,
                "label": "Cancellation in progress"
            },
            {
                "id": 6,
                "count": 0,
                "label": "Deletion in progress"
            },
            {
                "id": 8,
                "count": 0,
                "label": "Expired"
            },
            {
                "id": 7,
                "count": 0,
                "label": "Deleted"
            }
        ]
    }
  },
  {
    "id": 40305,
    "widget_data": {
        "filter_type": "all_activities",
        "category_type": "assignee_id",
        "category_label": "Assigned to",
        "options": null,
        "items_count": 135,
        "module_url": "/a/journeys/activities/view/",
        "module_type": "journeys",
        "chart_details": [
            {
                "id": 19879,
                "count": 67,
                "label": "FSAgent1 (Me)"
            },
            {
                "id": 19897,
                "count": 33,
                "label": "agent 1"
            },
            {
                "id": 19883,
                "count": 35,
                "label": "Andrea"
            }
        ]
    }
  },
  {
    "id": 40306,
    "widget_data": {
        "filter_type": "all_activities",
        "category_type": "assignee_id",
        "category_label": "Assigned to",
        "options": null,
        "items_count": 135,
        "module_url": "/a/journeys/activities/view/",
        "module_type": "journeys",
        "chart_details": [
          {
            "id": 19879,
            "count": 67,
            "label": "FSAgent1 (Me)"
          },
          {
              "id": 19897,
              "count": 33,
              "label": "agent 1"
          },
          {
              "id": 19883,
              "count": 35,
              "label": "Andrea"
          }
        ]
    }
  }
]
export {
	widgetFormData,
	JOURNEY_REQUEST_FILTERS,
	JOURNEY_REQUEST_ACTIVITY_FILTERS,
	DEFAULT_JOURNEY_ACTIVITIES_WIDGET_DATA,
	CUSTOM_JOURNEY_ACTIVITIES_WIDGET_DATA
}
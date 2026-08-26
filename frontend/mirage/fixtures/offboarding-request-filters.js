export default [
  {
    "id": "all",
    "name": "All offboarding Requests",
    "default": true,
    "query_hash": [
      {
        "condition": "created_at",
        "operator": "is_greater_than",
        "value": "six_months",
        "type": "default"
      }
    ],
    "user_id": 29001377428
  },
  {
    "id": "my_open",
    "name": "My Open offboarding Requests",
    "default": true,
    "query_hash": [
      {
        "condition": "status",
        "operator": "is_in",
        "value": [
          "1",
          "3"
        ],
        "type": "default"
      },
      {
        "condition": "requester_id",
        "operator": "is_in",
        "value": [
          "0"
        ],
        "type": "default"
      },
      {
        "condition": "created_at",
        "operator": "is_greater_than",
        "value": "six_months",
        "type": "default"
      }
    ],
    "meta": {
      "requester_id": [
        {
          "deleted": false,
          "id": 29001377428,
          "name": "Fresh Stark"
        }
      ]
    },
    "user_id": 29001377428
  },
  {
    "id": "all_open",
    "name": "All Open offboarding Requests",
    "default": true,
    "query_hash": [
      {
        "condition": "status",
        "operator": "is_in",
        "value": [
          "1",
          "3"
        ],
        "type": "default"
      },
      {
        "condition": "created_at",
        "operator": "is_greater_than",
        "value": "six_months",
        "type": "default"
      }
    ],
    "user_id": 29001377428
  },
  {
    "id": "my_completed",
    "name": "My Completed offboarding Requests",
    "default": true,
    "query_hash": [
      {
        "condition": "status",
        "operator": "is_in",
        "value": [
          4
        ],
        "type": "default"
      },
      {
        "condition": "requester_id",
        "operator": "is_in",
        "value": [
          "0"
        ],
        "type": "default"
      },
      {
        "condition": "created_at",
        "operator": "is_greater_than",
        "value": "six_months",
        "type": "default"
      }
    ],
    "meta": {
      "requester_id": [
        {
          "deleted": false,
          "id": 29001377428,
          "name": "Fresh Stark"
        }
      ]
    },
    "user_id": 29001377428
  },
  // custom filters
  {
    "id": 12,
    "name": "All awaiting info and in progress requests",
    "created_at": "2024-04-15T09:04:59-04:00",
    "updated_at": "2024-04-15T09:04:59-04:00",
    "default": false,
    "visibility": 1,
    "user_id": 29001377428,
    "query_hash": [
      {
        "condition": "status",
        "operator": "is_in",
        "value": [
          "1", "3"
        ],
        "type": "default"
      },
      {
        "condition": "created_at",
        "operator": "is_greater_than",
        "value": "six_months",
        "type": "default"
      }
    ],
    "order_by": "created_at",
    "order_type": "desc",
    "per_page": 30
  }
]
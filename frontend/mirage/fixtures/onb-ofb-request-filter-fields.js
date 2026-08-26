export default [
  {
    "id": 1,
    "name": "requester_id",
    "label": "Initiator",
    "choices": [],
    "field_type": "default_requester",
    "position": 1,
    "default_field": true
  },
  {
    "id": 2,
    "name": "ticket_id",
    "label": "Parent Ticket ID",
    "choices": [],
    "field_type": "default_text",
    "position": 2,
    "default_field": true
  },
  {
    "id": 3,
    "name": "status",
    "label": "Request Status",
    "choices": [
      {
        "id": 1,
        "value": "Awaiting Information"
      },
      {
        "id": 2,
        "value": "Cancelled"
      },
      {
        "id": 3,
        "value": "Being Processed"
      },
      {
        "id": 4,
        "value": "Closed"
      }
    ],
    "field_type": "default_status",
    "position": 3,
    "default_field": true
  }
]
import { JOURNEY_TYPES_FOR_FILTERS } from "freshservice/mirage/fixtures/journey-types";

export const JOURNEY_REQUEST_FILTER_FIELDS = {
  "journey_request_filter_fields": [
      {
          "name": "status",
          "description": "Status",
          "id": 1,
          "label": "Status",
          "position": 1,
          "choices": [
              {
                  "id": 1,
                  "value": "In Progress"
              },
              {
                  "id": 2,
                  "value": "Completed"
              },
              {
                  "id": 3,
                  "value": "Failed"
              },
              {
                  "id": 5,
                  "value": "Cancelled"
              },
              {
                  "id": 7,
                  "value": "Deleted"
              },
              {
                  "id": 8,
                  "value": "Expired"
              }
          ],
          "field_type": "default_multiselect_dropdown"
      },
      {
          "name": "type",
          "description": "Journey Type",
          "id": 2,
          "label": "Journey Type",
          "position": 2,
          "choices": JOURNEY_TYPES_FOR_FILTERS,
          "field_type": "type_multiselect_dropdown"
      },
      {
          "name": "requester_id",
          "description": "Requester",
          "id": 3,
          "label": "Requester",
          "position": 3,
          "choices": [],
          "field_type": "default_requester"
      },
      {
          "name": "owner_id",
          "description": "Journey Request Owner",
          "id": 4,
          "label": "Journey Request Owner",
          "position": 4,
          "choices": [],
          "field_type": "default_agent"
      },
      {
          "name": "requested_for_id",
          "description": "Requested For",
          "id": 5,
          "label": "Requested For",
          "position": 5,
          "choices": [],
          "field_type": "default_requester"
      },
      {
          "name": "created_at",
          "description": "Start Date",
          "id": 6,
          "label": "Start Date",
          "position": 6,
          "choices": [],
          "field_type": "default_dependent_date_range"
      },
      {
          "name": "end_date",
          "description": "Closed Date",
          "id": 7,
          "label": "Closed Date",
          "position": 7,
          "choices": [],
          "field_type": "default_dependent_date_range"
      }
  ]
}
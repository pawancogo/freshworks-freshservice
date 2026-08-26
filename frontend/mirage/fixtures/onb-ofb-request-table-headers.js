

const requestTableHeaders = [
  {
      "name": "subject",
      "position": 1,
      "nested": null,
      "selected": true,
      "fixed": true,
      "field_type": null,
      "date_only": null,
      "frozen": false,
      "key": "subject"
  },
  {
      "name": "display_id",
      "position": 1,
      "nested": null,
      "selected": true,
      "fixed": true,
      "field_type": null,
      "date_only": null,
      "frozen": false,
      "key": "display_id"
  },
  {
      "name": "initiator",
      "position": 2,
      "nested": null,
      "selected": true,
      "fixed": true,
      "field_type": null,
      "date_only": null,
      "frozen": false,
      "label": "Initiator",
      "key": "initiator.name"
  },
  {
      "name": "created_at",
      "position": 3,
      "nested": null,
      "selected": true,
      "fixed": null,
      "field_type": null,
      "date_only": null,
      "frozen": false,
      "label": "Created On",
      "key": "created_at"
  },
  {
      "name": "status",
      "position": 4,
      "nested": null,
      "selected": true,
      "fixed": null,
      "field_type": null,
      "date_only": null,
      "frozen": false,
      "label": "Request Status",
      "key": "status_name"
  },
  {
      "name": "child_ticket_progress",
      "position": 5,
      "nested": null,
      "selected": true,
      "fixed": null,
      "field_type": null,
      "date_only": null,
      "frozen": false,
      "label": "Child Tickets Progress",
      "key": "child_tickets"
  },
  {
      "name": "cf_employee_name",
      "position": null,
      "nested": null,
      "selected": false,
      "fixed": null,
      "field_type": "custom_text",
      "date_only": null,
      "frozen": false,
      "label": "Employee Name",
      "key": "custom_fields.cf_employee_name"
  },
  {
      "name": "cf_job_title",
      "position": null,
      "nested": null,
      "selected": false,
      "fixed": null,
      "field_type": "custom_text",
      "date_only": null,
      "frozen": false,
      "label": "Job Title",
      "key": "custom_fields.cf_job_title"
  },
  {
      "name": "cf_department",
      "position": null,
      "nested": null,
      "selected": false,
      "fixed": null,
      "field_type": "custom_lookup_bigint",
      "date_only": null,
      "frozen": false,
      "label": "Department",
      "key": "custom_fields.cf_department"
  },
  {
      "name": "cf_location",
      "position": null,
      "nested": null,
      "selected": false,
      "fixed": null,
      "field_type": "custom_lookup_bigint",
      "date_only": null,
      "frozen": false,
      "label": "Location",
      "key": "custom_fields.cf_location"
  }
]

const dateOfJoining = {
    "name": "cf_date_of_joining",
    "position": null,
    "nested": null,
    "selected": false,
    "fixed": null,
    "field_type": "custom_date_time",
    "date_only": null,
    "frozen": false,
    "label": "Date of joining",
    "key": "custom_fields.cf_date_of_joining"
}

const lastWorkingDate = {
    "name": "cf_last_working_date_date",
    "position": null,
    "nested": null,
    "selected": false,
    "fixed": null,
    "field_type": "custom_date_time",
    "date_only": null,
    "frozen": false,
    "label": "Last working date",
    "key": "custom_fields.cf_last_working_date_date"
}

const onbRequestTableHeaders = [ ...requestTableHeaders, dateOfJoining ];
onbRequestTableHeaders[0].label = "Onboarding Request";

const ofbRequestTableHeaders = [ ...requestTableHeaders, lastWorkingDate ];
ofbRequestTableHeaders[0].label = "Offboarding Request";

export {
    onbRequestTableHeaders,
    ofbRequestTableHeaders
}
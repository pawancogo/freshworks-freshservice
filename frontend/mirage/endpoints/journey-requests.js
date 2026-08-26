import Response from "ember-cli-mirage/response";
import REQUESTERS from 'freshservice/mirage/fixtures/requesters';
import JOURNEY_TASK_FORMS from 'freshservice/mirage/fixtures/journey-task-forms';
import JOURNEY_REQUEST_ACTIVITY_FORM_FIELDS from 'freshservice/mirage/fixtures/journey-request-activity-form-fields';
import { JOURNEY_REQUEST_HEADERS } from "freshservice/mirage/fixtures/journey-request-headers";
import { JOURNEY_REQUEST_FILTERS } from "freshservice/mirage/fixtures/journey-request-filters";
import { JOURNEY_REQUEST_FILTER_FIELDS } from "freshservice/mirage/fixtures/journey-request-filter-fields";
import { JOURNEY_TYPES_FLAT } from "freshservice/mirage/fixtures/journey-types";
import { JOURNEY_REQUEST_PRIVILEGES, JOURNEY_REQUEST_ACTIVITY_PERMISSION_MAP as PERMISSIONS } from "freshservice/constants/module-journeys";
import JOURNEY_DATA from 'freshservice/mirage/fixtures/journey-data';
import approvalChains from 'freshservice/mirage/fixtures/approval_chains';
import { FEATURE_DOWNGRADE_CODE } from 'freshservice/constants/app-constants';

export default function journeyRequestsRoutes(server) {

  function getPrivileges(server) {
    if (server.allPrivileges) {
      return [JOURNEY_REQUEST_PRIVILEGES.EDIT, JOURNEY_REQUEST_PRIVILEGES.DELETE, JOURNEY_REQUEST_PRIVILEGES.CANCEL];
    } else if (server.editPrivilege) {
      return [JOURNEY_REQUEST_PRIVILEGES.EDIT];
    } else if (server.deletePrivilege) {
      return [JOURNEY_REQUEST_PRIVILEGES.DELETE];
    } else if (server.cancelPrivilege) {
      return [JOURNEY_REQUEST_PRIVILEGES.CANCEL];
    }
    return [];
  }

  function getActivityPermissions(server) {
    const permissions = [];
    if (server.canSkipActivity) {
      permissions.push(PERMISSIONS.can_skip);
    }
    if (server.canUpdateActivity) {
      permissions.push(PERMISSIONS.can_update);
    }
    return permissions;
  }

  // Get the journey request details
  server.get('/api/_/journeys/requests/:id', (schema, request) => {
    const journeyRequest = schema.journeyRequests.find(request.params.id);
    const privileges = getPrivileges(server);
    return new Response(200, {}, {
      "journey_request": journeyRequest,
      "users": REQUESTERS,
      "journey_type": JOURNEY_TYPES_FLAT.find(type => type.journey_type_id === journeyRequest.journey_type_id),
      meta: {
        can_update_initiator_form: true,
        privileges: privileges
      }
    });
  });

  server.get('/api/_/journey_types/:id', (schema, request) => {
    const journeyType = schema.journeyTypes.find(request.params.id);
    return new Response(200, {}, {
      "journey_type": journeyType
    });
  });

  // Get the phases of a journey request
  server.get('/api/_/journeys/requests/:reqId/phases', (schema) => {
    const phases = schema.journeyRequestPhases.all().models;    
    return new Response(200, {}, { "journey_request_phases": phases });
  });

  server.post('/api/_/journeys/requests/:id/cancel', () => {
    if (server.isDowngrade) {
      return new Response(403, {}, { code: FEATURE_DOWNGRADE_CODE });
    }
    return new Response(200, {}, { success: true });
  });

  server.delete('/api/_/journeys/requests/:id', () => {
    if (server.isDowngrade) {
      return new Response(403, {}, { code: FEATURE_DOWNGRADE_CODE });
    }
    return new Response(200, {}, { success: true });
  });

  // Get all the activities of a journey request
  server.get('/api/_/journeys/requests/:reqId/activities', (schema) => {
    const activities = schema.journeyRequestActivities.all().models;
    if (server.isDowngrade) {
      return new Response(403, {}, { code: FEATURE_DOWNGRADE_CODE });
    }
    return new Response(200, {}, { 
      "journey_request_activities": activities,
      "users": REQUESTERS,
      "meta": {
        "count": 100,
        "page": 1,
        "per_page": 10,
        "total_pages": 10
      } 
    });
  });

  server.get('/api/_/journeys/requests/:reqId/activities/:id', (schema, request) => {
    const activity = schema.journeyRequestActivities.find(request.params.id);
    const privileges = getPrivileges(server);
    const permissions = getActivityPermissions(server);
    return new Response(200, {}, {
      "journey_request_activity": activity,
      "meta": {
        privileges: privileges,
        permissions: permissions,
      },
      "users": REQUESTERS
    });
  });

  // Get the activities of a phase of a journey request
  server.get('/api/_/journeys/requests/:reqId/phases/:phaseId/activities', (schema) => {
    const activities = schema.journeyRequestActivities.all().models;
    if (server.isDowngrade) {
      return new Response(403, {}, { code: FEATURE_DOWNGRADE_CODE, suppressErrorFlash: true });
    }
    return new Response(200, {}, { 
      "journey_request_activities": activities, 
      "users": REQUESTERS,
      "meta": {
        "count": 100,
        "page": 1,
        "per_page": 10,
        "total_pages": 10
      } 
    });
  });

  server.post('/api/_/journeys/requests/:reqId/activities/list', (schema) => {
    const activities = schema.journeyRequestActivities.all().models;
    return new Response(200, {}, { 
      "journey_request_activities": activities,
      "users": REQUESTERS,
      "meta": {
        "count": 100,
        "page": 1,
        "per_page": 10,
        "total_pages": 10
      } 
    });
  });

  server.post('/api/_/journeys/requests');

  server.put('/api/_/journeys/requests/:id', (schema, request) => {
    let requestBody = JSON.parse(request.requestBody);
    let id = request.params.id;
    let journeyRequest = schema.journeyRequests.find(id);

    journeyRequest.update(requestBody);
  });

  server.post('/api/_/journeys/requests/:id/activities/reminder', (schema, request) => {
    const requestBody = JSON.parse(request.requestBody);
    const displayIds = requestBody.display_ids || [];

    return {
      success: "partial",
      total_count: displayIds.length,
      success_count: displayIds.length - 1,
      failed_count: 1,
      errors: [
        {
          display_ids: [displayIds[0]],
          code: "invalid_status",
          message: "The activity is already completed"
        }
      ]
    };
  });

  server.patch('/api/_/journeys/requests/:reqId/activities/:activityId', (schema, request) => {
    if (server.isManualOverrideRequired) {
      return new Response(400, {}, { error_code: 'manual_override_required' });
    }
    const requestBody = JSON.parse(request.requestBody);
    const journeyRequestActivity = schema.journeyRequestActivities.find(request.params.activityId);
    journeyRequestActivity.update(requestBody);

    return new Response(200, {}, { "journey_request_activity": journeyRequestActivity, "users": REQUESTERS });
	});

  // PATCH /api/_/journeys/requests/1
  server.patch('/api/_/journeys/requests/:id', (schema, request) => {
    const requestBody = JSON.parse(request.requestBody);
    const journeyRequest = schema.journeyRequests.find(request.params.id);
    journeyRequest.update(requestBody);

    return new Response(200, {}, { "journey_request": journeyRequest, "users": REQUESTERS });
  });

  server.post('/api/_/journeys/requests/:reqId/activities/:activityId/reminder', () => {
    return new Response(200, {}, {
      "message": "Reminder sent successfully."
    });
  });

  server.post('/api/_/journeys/requests/:reqId/activities/:activityId/skip', () => {
    return new Response(200);
  });

  server.get('/api/_/journeys/requests/activities/filter_fields', () => {
    return new Response(200, {}, {
      "journey_request_activities_filter_fields": JOURNEY_REQUEST_ACTIVITY_FORM_FIELDS
    });
  });

  server.get('api/_/employee_journeys/requests/headers', () => {
    return new Response(200, {}, JOURNEY_REQUEST_HEADERS);
  });

  server.get('api/_/employee_journeys/requests/filters', () => {
    return new Response(200, {}, JOURNEY_REQUEST_FILTERS);
  });

  server.post('api/_/employee_journeys/requests/filters', (schema, request) => {
    const payload = JSON.parse(request.requestBody);
    const journey_request_filter = {
      id: 25,
      name: payload.name || 'Custom filter',
      user_id: 1,
      default: false,
      visibility: payload.visibility || '3',
      query_hash: payload.query_hash,
      order_by: payload.order_by || 'created_at',
      order_type: payload.order_type || 'desc',
      ...payload
    };
    return new Response(201, {}, { journey_request_filter });
  });

  server.get('api/_/journeys/requests/filter_fields', () => {
    return new Response(200, {}, JOURNEY_REQUEST_FILTER_FIELDS);
  });

  server.post('api/_/journeys/requests/list', (schema, request) => {
    const urlParams = new URLSearchParams(request.url.split('?')[1] || '');
    const page = parseInt(urlParams.get('page') || '1', 10);
    const perPage = parseInt(urlParams.get('per_page') || '30', 10);
    const journeyRequests = schema.journeyRequests.all().models;
    const totalCount = journeyRequests.length;
    const start = (page - 1) * perPage;
    const paginated = journeyRequests.slice(start, start + perPage);
    return new Response(200, {}, {
      journey_requests: paginated,
      journey_types: JOURNEY_TYPES_FLAT,
      meta: {
        page,
        per_page: perPage,
        total_count: totalCount,
        total_pages: Math.ceil(totalCount / perPage) || 1
      }
    });
  });

  server.get('api/_/journeys/requests', (schema) => {
    return new Response(200, {}, {
      journey_requests: schema.journeyRequests.all().models,
      journey_types: JOURNEY_TYPES_FLAT
    });
  });

  server.get('/api/_/employee_journeys/tasks/:id', (schema, request) => {
    const task = server.create('journey-task');
    return new Response(200, {}, {
      it_task: {
        id: request.params.id,
        ...task,
      }
    });
  });

  server.get('/api/_/employee_journeys/tasks/:taskId/form', () => {
    return new Response(200, {}, JOURNEY_TASK_FORMS[0]);
  });

  server.put('/api/_/employee_journeys/tasks/:id', () => {
    return new Response(200);
  });

  server.get('/api/_/journeys/requests/:reqId/activities/:activityId/journey_data', () => {
    return new Response(200, {}, JOURNEY_DATA);
  });

  server.get('/api/_/journeys/requests/:reqId/activities/:activityId/approval_chain', () => {
    return { approval_chain: approvalChains };
  });

  // v2 filters API (used when esm_jr_contextual_fields is enabled)
  server.get('api/_/employee_journeys/requests/v2/filters', () => {
    return new Response(200, {}, JOURNEY_REQUEST_FILTERS);
  });

  server.post('api/_/employee_journeys/requests/v2/filters', (_schema, request) => {
    const requestBody = JSON.parse(request.requestBody);
    const journey_request_filter = {
      id: 25,
      name: requestBody.name || 'Custom filter',
      user_id: 1,
      default: false,
      visibility: requestBody.visibility || '3',
      query_hash: requestBody.query_hash,
      order_by: requestBody.order_by || 'created_at',
      order_type: requestBody.order_type || 'desc',
      ...requestBody
    };
    return new Response(201, {}, { journey_request_filter });
  });

  server.get('api/_/employee_journeys/requests/v2/headers', () => {
    return new Response(200, {}, JOURNEY_REQUEST_HEADERS);
  });

  server.put('api/_/employee_journeys/requests/v2/filters/:id/star', (_schema, request) => {
    return { starred_journey_request_filters: [request.params.id] };
  });

  server.put('api/_/employee_journeys/requests/v2/filters/:id/unstar', () => {
    return { starred_journey_request_filters: [] };
  });

  server.delete('api/_/employee_journeys/requests/v2/filters/:id', () => {
    return new Response(200, {}, {});
  });

  server.put('api/_/employee_journeys/requests/v2/filters/:id', (_schema, request) => {
    const payload = JSON.parse(request.requestBody);
    const journey_request_filter = {
      id: request.params.id,
      name: payload.name || 'Modified custom filter',
      user_id: 1,
      default: false,
      visibility: payload.visibility || '3',
      query_hash: payload.query_hash,
      ...payload
    };
    return new Response(200, {}, { journey_request_filter });
  });
}
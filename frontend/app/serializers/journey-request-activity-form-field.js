import ApplicationSerializer from './application';

export default class JourneyRequestActivityFormFieldSerializer extends ApplicationSerializer {
  normalizeResponse(store, primaryModelClass, payload, id, requestType) {
    let formattedPayload = {
      journey_request_activity_form_fields: payload.journey_request_activities_filter_fields
    };

    return super.normalizeResponse(store, primaryModelClass, formattedPayload, id, requestType);
  }
} 
import JourneyBaseAdapter from './journey-base';
import { HTTP_STATUS_CODES } from '../constants/http-status-codes';

export default class JourneyRequestActivityAdapter extends JourneyBaseAdapter {
  query(store, type, query) {
    if (query.query_hash) {
      const url = this.getApiUrl(query); // Always includes ?page & per_page
      // Send POST with the whole query object
      Object.keys(query).forEach(key => key !== 'query_hash' && delete query[key]);
      return this.ajax(url, 'POST', {
        data: query
      });
    } else {
      // Standard GET
      return super.query(store, type, query);
    }
  }

  urlForQuery(query) {
    const url = this.getApiUrl(query);
    // Don’t let Ember append params again to the URL
    Object.keys(query).forEach(key => delete query[key]);
    return url;
  }

  getApiUrl(query) {
    const phaseSegment = query.phaseId && !query.query_hash ? `phases/${query.phaseId}/` : '';
    const trailingUrlSegment = query.query_hash ? `/list` : '';
    const baseUrl = `journeys/requests/${query.journeyRequestId}/${phaseSegment}activities${trailingUrlSegment}`;

    // Make sure page and per_page are always included as URL params
    const params = new URLSearchParams();
    if (query.page) params.append('page', query.page);
    if (query.per_page) params.append('per_page', query.per_page);

    return `${this.host}/${baseUrl}?${params.toString()}`;
  }

  handleResponse(status, headers, payload, requestData) {
    if ([HTTP_STATUS_CODES.Forbidden, HTTP_STATUS_CODES.Unauthorized, HTTP_STATUS_CODES.NotFound].includes(status)) {
      let error = new Error(payload.message);
      Object.assign(error, payload);
      error.suppressErrorFlash = true;
      return error;
    }
    return super.handleResponse(status, headers, payload, requestData);
  }
}

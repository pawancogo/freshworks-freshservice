import ApplicationAdapter from './application';
import { inject as service } from '@ember/service';

export default class JourneyRequestActivityFilterAdapter extends ApplicationAdapter {
  @service('request-header') requestHeaderService;

  pathForType = () => {
    return 'employee_journeys/requests/activities/filters'
  }

  get headers() {
    return {...super.headers, ...this.requestHeaderService.headers};
  }
}

import ApplicationAdapter from './application';
import { inject as service } from '@ember/service';

export default class JourneyRequestFilterAdapter extends ApplicationAdapter {
  @service('request-header') requestHeaderService;
  @service currentAccount;

  pathForType = () => {
    const hasAdvancedFilters = this.currentAccount.hasTempFeature('esm_jr_contextual_fields');
    return `employee_journeys/requests${hasAdvancedFilters ? '/v2' : ''}/filters`;
  }

  get headers() {
    return {...super.headers, ...this.requestHeaderService.headers};
  }
}
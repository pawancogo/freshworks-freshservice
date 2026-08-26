import ApplicationAdapter from './application';
import { inject as service } from '@ember/service';

export default class JourneyRequestTableHeaderAdapter extends ApplicationAdapter {
	@service('request-header') requestHeaderService;
	@service currentAccount;

  pathForType = () => {
    const hasAdvancedFilters = this.currentAccount.hasTempFeature('esm_jr_contextual_fields');
    return `employee_journeys/requests${hasAdvancedFilters ? '/v2' : ''}/headers`;
  }

  get headers() {
    return {...super.headers, ...this.requestHeaderService.headers};
  }
}
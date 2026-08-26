import MicroserviceAdapter from './microservice';
import { inject as service } from '@ember/service';

export default class JourneyBaseAdapter extends MicroserviceAdapter {
    @service('request-header') requestHeaderService;

    microserviceModule = {
        name: 'journey'
    };
    namespace = `journeys`;

    ajaxOptions(url, type, options) {
      const hash = super.ajaxOptions(url, type, options);
      hash.headers = {...hash.headers, ...this.requestHeaderService.headers}; // To add accept-language header in all apis.
      return hash;
    }
}

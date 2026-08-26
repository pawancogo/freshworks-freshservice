import ApplicationAdapter from './application';
import { inject as service } from '@ember/service';

export default class JourneyTypeAdapter extends ApplicationAdapter {
  @service('request-header') requestHeaderService;

  get headers() {
    return {...super.headers, ...this.requestHeaderService.headers};
  }
}
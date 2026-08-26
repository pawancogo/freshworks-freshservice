import ApplicationAdapter from './application';
import ENV from 'freshservice/config/environment';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class BusinessObjectAdapter extends ApplicationAdapter {
  pathForType() {
      return 'custom_objects';
  }

  baseUrl = `${ENV.environment === 'development' ? ENV.APP.hostURL : ''}/api/_`;

  buildURL (modelName, id, snapshot, requestType, query) {
    if (ENV.environment === 'test') {
      this.host = super.host; 
    } else {
      if (requestType === 'query' && query.isGlobal) {
        this.host = `${this.baseUrl}/ws/${GLOBAL_WORKSPACE_DISPLAY_ID}`;
      } else {
        this.host = `${this.baseUrl}${window.location.pathname.split(ENV.rootURL)[0]}`;
      }
    }
    delete query?.isGlobal;
    return super.buildURL(...arguments);
  }
}

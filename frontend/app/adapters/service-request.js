import ApplicationAdapter from './application';

export default class ServiceRequestAdapter extends ApplicationAdapter {
	namespace = 'catalog/service-items';

	urlForCreateRecord(modelName, snapshot) {
    return `${this.host}/${this.namespace}/${snapshot.attributes().itemId}/place-request`;
  }
}

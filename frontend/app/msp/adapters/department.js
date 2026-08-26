import ApplicationAdapter from 'freshservice/adapters/application';
import { inject as service } from '@ember/service';
import { decamelize } from '@ember/string';

export default class Department extends ApplicationAdapter {
	@service currentAccount;

  urlForFindRecord (id, modelName, snapshot) {
    return `${this.host}/departments/${id}?workspace_id=${snapshot?.adapterOptions?.clientId}`;
  }

  urlForQuery(query) {
    // Removing query param with empty values
    Object.keys(query).forEach((key) => {
      if (!query[key]) {
        delete query[key];
      }
    });
    if (query.order_by) {
      query.order_by = decamelize(query.order_by);
    }
    return query.q ? `${this.host}/departments/es_search` : `${this.host}/departments`;
  }

  urlForCreateRecord() {
    return `${this.host}/departments`;
  }

  urlForUpdateRecord(id) {
    return `${this.host}/departments/${id}`;
  }

  urlForDeleteRecord(id) {
    return `${this.host}/departments/${id}`;
  }
}

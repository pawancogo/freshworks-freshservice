import Requester from 'freshservice/adapters/requester';
import { inject as service } from '@ember/service';

export default class MspRequester extends Requester {
	@service currentAccount;

  urlForFindRecord(id, modelName, snapshot) {
    return `${this.host}/requesters/${id}/?workspace_id=${snapshot.adapterOptions.clientId}`;
  }

  urlForQuery(query) {
    // Removing query param with empty values
    Object.keys(query).forEach((key) => {
      if (!query[key]) {
        delete query[key];
      }
    });
    return query.q ? `${this.host}/requesters/es_search` : `${this.host}/requesters`;
  }

  urlForCreateRecord() {
    return `${this.host}/requesters`;
  }

  urlForUpdateRecord(id) {
    return `${this.host}/requesters/${id}`;
  }

}

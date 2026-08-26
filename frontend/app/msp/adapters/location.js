import Location from 'freshservice/adapters/location';
import { inject as service } from '@ember/service';
import { decamelize } from '@ember/string';

export default class MspLocation extends Location {
	@service currentAccount;

  urlForFindRecord(id) {
    return `${this.host}/locations/${id}`;
  }

  urlForQuery(query) {
    // Removing query param with empty values
    Object.keys(query).forEach((key) => {
      if (!query[key]) {
        delete query[key];
      }
    });
    if (query.order_by) {
      query.order_by = query.order_by === 'zipcode' ? 'zip' : decamelize(query.order_by);
    }
    return query.q ? `${this.host}/locations/es_search` : `${this.host}/locations`;
  }

  urlForCreateRecord() {
    return `${this.host}/locations`;
  }

  urlForUpdateRecord(id) {
    return `${this.host}/locations/${id}`;
  }

  urlForDeleteRecord(id) {
    return `${this.host}/locations/${id}`;
  }

}

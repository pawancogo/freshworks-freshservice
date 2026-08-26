import ApplicationAdapter from './application';
import { isPresent } from '@ember/utils';

export default class ChangeTemplateAdapter extends ApplicationAdapter {
  urlForQuery(query) {
    if(isPresent(query) && query.q) {
      return `${this.host}/change-templates/search`
    } else {
      return `${this.host}/change-templates`;
    }
	}

  urlForFindAll() {
    return `${this.host}/change-templates`;
  }

  urlForFindRecord(id) {
    return `${this.host}/change-templates/${id}?include=planning_fields`;
  }
}

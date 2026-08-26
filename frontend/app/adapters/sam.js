import ApplicationAdapter from './application';

export default class Sam extends ApplicationAdapter {
  urlForQuery(query, modelName) {
    switch (modelName) {
      case 'sam':
        if (query.id) {
          return this.host+'/applications/'+query.id;
        } else if (query.search_term) {
          return this.host+'/applications';
        } else {
          return this.host+'/applications';
        }

      default:
        return super.urlForQuery(...arguments);
    }
  }

  urlForUpdateRecord(id, modelName, snapshot) {
    let url = super.urlForUpdateRecord(...arguments);
    
    if (snapshot.adapterOptions && snapshot.adapterOptions.inlineEdit) {
      url += '?inline_edit=true';
    }

    return url;
  }

  pathForType() {
    return 'applications';
  }
}

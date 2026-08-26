import ApplicationAdapter from './application';

export default class siteAdapter extends ApplicationAdapter {

  namespace = 'sharepoint-connectors'

  urlForQuery(query) {
    const url = super.urlForQuery(query);
    return `${url}/${query.sharepointConnectorId}/sites`;
  }

  sortQueryParams(query) {
    return { skip_token: query.skip_token };
  }
}
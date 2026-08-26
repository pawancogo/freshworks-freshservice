import ApplicationAdapter from './application';

export default class ApplicationCategory extends ApplicationAdapter {
    urlForQuery(query, modelName) {
		switch (modelName) {
			case 'application-category':
				return this.host + '/application_categories/suggest';
			default:
				return super.urlForQuery(...arguments);
		}
	}
}

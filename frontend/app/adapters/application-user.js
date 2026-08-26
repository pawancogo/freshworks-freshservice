import ApplicationAdapter from './application';

export default class ApplicationUser extends ApplicationAdapter {
  urlForQuery(query) {
		return this.host+'/applications/'+query.id+'/users';
	}
}

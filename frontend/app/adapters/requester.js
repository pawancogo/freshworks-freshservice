import ApplicationAdapter from './application';

export default class RequesterAdapter extends ApplicationAdapter {
	/**
 * -> Used reqType autoCompleteURL as there's no other API for requesters search
 * -> For reqType userIds, changed to users API as need to fetch requesters through array of ids
 */
	urlForQuery(query) {
		if (query.reqType === 'autoCompleteURL') {
			let queryParams = query.searchTerm;
			delete query.searchTerm;
			delete query.reqType;
			return `${this.host}/search/autocomplete/requesters/?q=${queryParams}&helpdesk_agent=false`;
		} else if (query.reqType === 'userIds') {
			let ids = query.id;
			delete query.id;
			delete query.reqType;
			return `${this.host}/users?id=${ids}`;
		}
		return super.urlForQuery(...arguments);
	}
}
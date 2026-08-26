import ApplicationAdapter from './application';

export default class PurchaseOrderAdapter extends ApplicationAdapter {
	urlForQuery(query) {
		if(query?.adapterOptions?.url) {
			const url = query.adapterOptions.url;
			delete query.adapterOptions;
			return `${this.host}/${url}`;
		}

		return super.urlForQuery(...arguments);
	}
}

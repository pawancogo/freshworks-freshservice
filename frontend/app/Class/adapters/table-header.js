import ApplicationAdapter from 'freshservice/adapters/application';
import { pluralize } from 'ember-inflector';
import { inject as service } from '@ember/service';

export default class TableHeader extends ApplicationAdapter {
	@service('request-header') requestHeaderService;
	
	_headersUrl = (module) => `${this.host}/${pluralize(module)}/headers`;

	get headers() {
		return this.requestHeaderService.headers;
	}

	urlForFindAll(module) {
		return this._headersUrl(module);
	}

	urlForQuery(module) {
		return this._headersUrl(module);
	}
}

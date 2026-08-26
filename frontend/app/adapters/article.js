import ApplicationAdapter from './application';
import { InvalidError } from '@ember-data/adapter/error';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

export default class Article extends ApplicationAdapter {
    namespace = 'solutions';


	urlForQuery(query, modelName) {
		const url = super.urlForQuery(query, modelName);
		if(query?.status_filter && query?.status_filter === true){
			delete query?.status_filter;
			return `${url}/filter`;
		}

		return url;
	}

    urlForFindRecord(id, modelName, snapshot) {
        if (snapshot.adapterOptions?.module) {
            let { entityId, module } = snapshot.adapterOptions;

            return `${this.host}/${module}/${entityId}/solutions/${id}`;
        }
        return super.urlForFindRecord(...arguments);
    }

		urlForUpdateRecord(id, modelName, snapshot) {
			const url = super.urlForUpdateRecord(...arguments);

			return `${url}${snapshot.adapterOptions?.currentVersion ? `?current_version=${snapshot.adapterOptions.currentVersion}` : ''}`;
		}

		// To handle non body param related errors in Article update (Added mainly for version mismatch error)
		handleResponse(status, headers, payload) {
			if(status === HTTP_STATUS_CODES.BadRequest && payload.code) {
				return new InvalidError([{ code: payload.code, message: payload.message }]);
			}
			return super.handleResponse(...arguments);
		}
}

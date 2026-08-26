// Custom store for ember-infinity to work with CI and Services API endpoints
// Extends EmberInfinityCustomStore and overrides query to fetch from API
import ArrayProxy from '@ember/array/proxy';
import EmberInfinityCustomStore from './ember-infinity-custom-store';

import { resolve } from 'rsvp';
import { pluralize } from 'ember-inflector';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';

export default class CiServicesInfinityStore extends EmberInfinityCustomStore {
	@service fetch;

	/**
	 * Override query to fetch from API on demand
	 * @param {String} type - 'ci' or 'service'
	 * @param {Object} params - Query parameters including page, per_page, moduleName, parentModelId, associationType
	 * @returns {Promise} Promise that resolves to an ArrayProxy with content and meta
	 */
	query(type, params = {}) {
		const { page = 1, moduleName, parentModelId, associationType } = params;
		
		if (!moduleName || !parentModelId || !associationType) {
			return resolve(ArrayProxy.create({ 
				content: A([]),
				meta: { total_pages: 0, total_count: 0 }
			}));
		}

		const url = `${pluralize(moduleName)}/${parentModelId}/associated-cis?page=${page}&association_type=${associationType}`;
		
		return this.fetch.request(url).then((res) => {
			const content = A(res.data || []);
			const meta = {
				total_pages: res.meta?.total_pages || 0,
				total_count: res.meta?.total_count || 0
			};

			// Return ArrayProxy with content and meta as ember-infinity expects
			// We don't need to persist to container since we fetch on demand
			return ArrayProxy.create({ content, meta });
		});
	}
}

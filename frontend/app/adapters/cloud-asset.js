import { CLOUD_API_CONFIG } from 'freshservice/constants/assets/cloud-assets-list-view';
import ApplicationAdapter from './application';

export default class CloudAssetAdapter extends ApplicationAdapter {
	urlForQuery(query, modelName) {
		if (CLOUD_API_CONFIG.LIST_VIEW.INCLUDE_TYPE_FIELDS) {
			query.include = 'type_fields';
			if (query.order_by?.startsWith('type_fields.')) {
				query.order_by = query.order_by.split('type_fields.')[1];
			}
		}
		// TODO: Add url changing logic if filter conditions are present
		return super.urlForQuery(query, modelName);
	}

	pathForType() {
		return CLOUD_API_CONFIG.LIST_VIEW.URL_NAMESPACE;
	}
}

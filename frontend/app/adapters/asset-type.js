import ApplicationAdapter from './application';

export default class AssetTypeAdapter extends ApplicationAdapter {
	urlForQuery(_query /**, modelName */) {
		const refId = _query.asset_type_ref_id;
		if (refId) {
			delete _query.asset_type_ref_id;
			return `${this.host}/asset_types/subtypes?ref_id=${refId}`;
		} else {
			return super.urlForQuery(...arguments);
		}
	}
}

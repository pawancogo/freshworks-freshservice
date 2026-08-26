import ApplicationAdapter from './application';

export default class AssetTypeFieldAdapter extends ApplicationAdapter {
	urlForQuery(_query /**, modelName */) {
		const assetTypeId = _query.asset_type_id;
		if (assetTypeId) {
			delete _query.asset_type_id;
			return `${this.host}/asset_types/${assetTypeId}/fields`;
		} else {
			return super.urlForQuery(...arguments);
		}
	}
}

import ApplicationSerializer from './application';

export default class AssetTypeField extends ApplicationSerializer {

	normalizeResponse(store, ModelClass, payload, id, requestName) {
		const { asset_type_fields } = payload;
		asset_type_fields.forEach(field => {
			field.id = field.field_header;
		});
		return super.normalizeResponse(store, ModelClass, payload, id, requestName);
	}
}

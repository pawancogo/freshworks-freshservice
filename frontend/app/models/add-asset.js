import Model, { attr, belongsTo } from '@ember-data/model';
import { fragment, fragmentArray } from 'ember-data-model-fragments/attributes';

// This model is dummy. We are creating the prop as dynamic in the purchanse order details page.
export default class AddAsset extends Model {
	// General fields
	@attr('string') name;
	@attr('string') asset_tag;
	@attr('number') asset_type_id;
	@attr('string') impact;
	@attr('string') description;
	@attr('string') usage_type;
	@attr('iso-date') end_of_life;

	// Assignment fields.
	@attr({}) location_id;
	@attr({}) department_id;
	@attr({}) agent_id;
	@attr({}) user_id;
	@attr({}) group_id;
	@attr('iso-date') assigned_on;

	@attr('number') workspaceId;
	@belongsTo('workspace', { async: true }) workspace;

	@fragment('fragments/add-asset/custom-field', {
		defaultValue() {
			return {}
		}
	}) customField;

	@fragmentArray('fragments/add-asset/asset', {}) assets;
}

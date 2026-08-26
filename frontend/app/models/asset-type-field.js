import Model from '@ember-data/model';
import attr from 'ember-data/attr';

export default class AssetTypeFieldModel extends Model {
	@attr('string') fieldHeader;
	@attr('raw') fields;
	@attr('number') assetTypeId;
	@attr() subAssetTypeIds;
}

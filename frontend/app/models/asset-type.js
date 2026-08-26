import Model from '@ember-data/model';
import attr from 'ember-data/attr';

export default class AssetTypeModel extends Model {
    @attr('string') name;
    @attr('string') description;
    @attr('boolean') visible;
    @attr('date') createdAt;
    @attr('date') updatedAt;
    @attr('string') parentAssetTypeId;
    @attr('string') assetTypeRefId;

    toJSON() {
        let json = super.toJSON(...arguments);
        json.id = this.get('id');
        return json;
    }
}
import Model, { attr, belongsTo } from '@ember-data/model';
import { CMDB_SHOW_PAGE_PATH } from 'freshservice/constants/assets/asset-list-view';

export default class CloudAssetModel extends Model {
    // General fields
    
    @attr('number') displayId;
    @attr('string') name;
    @attr('string') description;
    @attr('number') assetTypeId;
    @attr('string') ciTypeName;
    @attr('string') impact;
    @attr('string') usageType;
    @attr('string') assetTag;

    @attr('number') userId;
    @attr('string') usedBy;

    @attr('number') groupId;
    @attr('string') groupName;
    
    @attr('number') departmentId;
    @attr('string') departmentName;

    @attr('number') locationId;
    @attr('string') locationName;
    
    @attr('number') locationId;
    @attr('string') locationName;

    @attr('number') agentId;
    @attr('string') agentName;
    
    @attr('string') authorType;

    @attr('boolean') isChecked;
    @attr('boolean') isCloudActionSupported;

    @attr('string') endOfLife;
    @attr('date', { readOnly: true }) assignedOn;
    @attr('date', { readOnly: true }) createdAt;
    @attr('date', { readOnly: true }) updatedAt;

    @attr('raw', {
        defaultValue() {
            return {};
        },
    }) typeFields;

    @attr('number') workspaceId;
    @belongsTo('workspace', { async: false }) workspace;

    get entityUrl() {
        return `${CMDB_SHOW_PAGE_PATH}/${this.displayId}?redirect_to=cloud_assets`
    }
}

import Model from '@ember-data/model';
import attr from 'ember-data/attr';
import { belongsTo } from 'ember-data/relationships';

export default class AssetModel extends Model {
    @attr("string") displayId;
    @attr("string") name;
    @attr("number") departmentId;
    @attr("string") departmentName;
    @attr("string") locationName;
    @attr("string") assetType;
    @attr("number") userId;
    @attr("string") userName;
    @attr("boolean") isCloudActionSupported;
    @attr("boolean") isHardware;
    @attr("string") hostName;
    @attr("boolean") assetPermission;

    @attr("number") assetState;
    @attr("iso-date") assignedOn;
    @attr("number") stage;

    @attr({}) impact;
    @belongsTo("department") department;
    @belongsTo("requester") user;

    // @attr({}) configItem;
}
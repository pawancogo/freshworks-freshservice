import Model, { attr, belongsTo } from '@ember-data/model';

export default class SyncHistoryModel extends Model {
    @attr('string') name;
    @attr('string') status;
    @attr('string') sourceInstanceName;
    @attr('string') syncedBy;
    @attr('string') updatedAt;

    @belongsTo('user') syncedBy;
}

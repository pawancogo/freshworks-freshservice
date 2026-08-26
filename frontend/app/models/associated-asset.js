import Model from '@ember-data/model';
import attr from 'ember-data/attr';
import { belongsTo } from 'ember-data/relationships';

export default class AssociatedAssetModel extends Model {
    @attr("string") assetType;
    @attr("number") quantity;
    @attr("number") requestedItemId;

    @belongsTo("asset") configItem;
    @attr({}) application;

    @attr('number') ticketId;
    @attr('number') problemId;
    @attr('number') changeId;
    @attr('number') releaseId;

    @belongsTo("ticket") ticket;
    @belongsTo('problem') problem;
    @belongsTo('change') change;
    @belongsTo('release') release;
}

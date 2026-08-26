import Model, { attr, belongsTo } from '@ember-data/model';

export default class InstanceConfigurationModel extends Model {
    @attr('string') title;
     @attr('string', { readOnly: true }) parentTitle;
    @attr('string', { readOnly: true }) moduleType;
    @attr('boolean', { readOnly: true }) selected;
    @attr('string', { readOnly: true }) internalUrl;
    @attr('number', { readOnly: true }) configSetItemId;
    
    @attr('number', { readOnly: true }) updatedBy;
    @attr('date', { readOnly: true }) updatedAt;

    @belongsTo('user') updatedBy;

    @attr('boolean') canSelect; // this is used to determine if the config is selectable
}

import Model, { attr } from '@ember-data/model';

export default class ConfigSetItemModel extends Model {
    @attr('string') title;
    @attr('string') status;
    @attr('string') moduleType;
    @attr('string') actionType;
    @attr('string') validationMessage;
    @attr('string', { readOnly: true }) internalUrl;
}

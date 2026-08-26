import Model, { attr } from '@ember-data/model';

export default class JourneyModel extends Model {
    @attr('number') journeyTypeId;
    @attr('string') name;
    @attr('string') description;
    @attr('raw', {
        defaultValue() {
            return {}
        }
    }) initiatorConfig;
}

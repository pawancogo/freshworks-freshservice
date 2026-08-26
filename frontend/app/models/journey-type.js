import Model, { attr } from '@ember-data/model';

export default class JourneyTypeModel extends Model {

	@attr('string') journeyTypeName;

}